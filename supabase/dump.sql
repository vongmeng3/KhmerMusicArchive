-- Archive dump made 2026-12-03 05:53 UTC
-- Your schemas, tables, functions, policies, triggers, grants and rows, plus storage bucket settings and policies.
-- No user accounts, no keys, no photo files. Email columns are replaced with placeholders.
begin;
set local check_function_bodies = off;
set local search_path = public, extensions;

create extension if not exists pgcrypto with schema extensions;
create extension if not exists "uuid-ossp" with schema extensions;

CREATE OR REPLACE FUNCTION public.rls_auto_enable()
 RETURNS event_trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog'
AS $function$
DECLARE
  cmd record;
BEGIN
  FOR cmd IN
    SELECT *
    FROM pg_event_trigger_ddl_commands()
    WHERE command_tag IN ('CREATE TABLE', 'CREATE TABLE AS', 'SELECT INTO')
      AND object_type IN ('table','partitioned table')
  LOOP
     IF cmd.schema_name IS NOT NULL AND cmd.schema_name IN ('public') AND cmd.schema_name NOT IN ('pg_catalog','information_schema') AND cmd.schema_name NOT LIKE 'pg_toast%' AND cmd.schema_name NOT LIKE 'pg_temp%' THEN
      BEGIN
        EXECUTE format('alter table if exists %s enable row level security', cmd.object_identity);
        RAISE LOG 'rls_auto_enable: enabled RLS on %', cmd.object_identity;
      EXCEPTION
        WHEN OTHERS THEN
          RAISE LOG 'rls_auto_enable: failed to enable RLS on %', cmd.object_identity;
      END;
     ELSE
        RAISE LOG 'rls_auto_enable: skip % (either system schema or not in enforced list: %.)', cmd.object_identity, cmd.schema_name;
     END IF;
  END LOOP;
END;
$function$
;

CREATE OR REPLACE FUNCTION public.is_reviewer()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select exists (select 1 from public.reviewers where user_id = (select auth.uid()));
$function$
;

CREATE OR REPLACE FUNCTION public.review_entry(entry_id uuid, decision text)
 RETURNS boolean
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if not public.is_reviewer() then
    return false;
  end if;
  if decision not in ('published', 'returned') then
    return false;
  end if;
  update public.entries set status = decision
    where id = entry_id and status = 'pending';
  return found;
end;
$function$
;

create table public.entries (
  id uuid default gen_random_uuid() not null,
  created_at timestamp with time zone default now(),
  owner uuid not null,
  title_en text not null,
  title_kh text not null,
  image text,
  type text not null,
  description_en text not null,
  description_kh text not null,
  contributor_en text not null,
  contributor_kh text not null,
  place_en text not null,
  place_kh text not null,
  youtube_url text,
  youtube_id text,
  tags text[],
  status text default 'pending'::text not null,
  constraint entries_pkey PRIMARY KEY (id)
);

create table public.reviewers (
  user_id uuid not null,
  constraint reviewers_pkey PRIMARY KEY (user_id)
);

insert into public.entries (id, created_at, owner, title_en, title_kh, image, type, description_en, description_kh, contributor_en, contributor_kh, place_en, place_kh, youtube_url, youtube_id, tags, status) overriding system value select id, created_at, owner, title_en, title_kh, image, type, description_en, description_kh, contributor_en, contributor_kh, place_en, place_kh, youtube_url, youtube_id, tags, status from json_populate_recordset(null::public.entries, '[{"id":"b56d84bf-d458-40a4-b0ad-dc9c8a6f715f","created_at":"2026-09-25T02:21:36.989708+00:00","owner":"c1ebb680-6833-48fe-b1cd-d7c9b87f9a16","title_en":"Chapei Dang Veng","title_kh":"ចាប៉ីដងវែង","image":"/images/ChapeiDangVeng.jpg","type":"instrument","description_en":"A traditional Cambodian two-stringed long-necked guitar, often played by master musicians who improvise poetic lyrics while accompanying themselves. Recognized by UNESCO as Intangible Cultural Heritage.","description_kh":"ចាប៉ីដងវែងជាឧបករណ៍ខ្សែពីរដងវែងបែបប្រពៃណីខ្មែរ ដែលជាញឹកញាប់លេងដោយអ្នកភ្លេងជំនាញ និងច្រៀងកំណាព្យភ្លាមៗអមជាមួយការលេងរបស់ខ្លួន។ ត្រូវបានអង្គការយូណេស្កូទទួលស្គាល់ជាបេតិកភណ្ឌវប្បធម៌អរូបី។","contributor_en":"Master Kong Nay","contributor_kh":"លោកគ្រូ គង់ ណៃ","place_en":"Phnom Penh, Cambodia","place_kh":"រាជធានីភ្នំពេញ ប្រទេសកម្ពុជា","youtube_url":"https://www.youtube.com/results?search_query=Chapei%20Dang%20Veng%20Khmer%20music","youtube_id":null,"tags":["instrument","Khmer music","Phnom Penh"],"status":"published"}, 
 {"id":"637ec569-59c0-46b4-bd31-b21dddd9092d","created_at":"2026-09-25T02:21:36.989708+00:00","owner":"c1ebb680-6833-48fe-b1cd-d7c9b87f9a16","title_en":"Pinpeat Ensemble","title_kh":"វង់ពិណពាទ្យ","image":"/images/Pinpeat.jpg","type":"instrument","description_en":"A classical Khmer orchestra featuring gongs, xylophones, drums, and oboes. This ensemble has accompanied royal ceremonies, dance dramas, and Buddhist rituals for over a thousand years.","description_kh":"វង់តន្ត្រីខ្មែរបុរាណដែលមានគង រនាត ស្គរ និងស្រឡៃ។ វង់តន្ត្រីនេះបានប្រគំអមព្រះរាជពិធី ល្ខោនរបាំ និងពិធីព្រះពុទ្ធសាសនាអស់រយៈពេលជាងមួយពាន់ឆ្នាំមកហើយ។","contributor_en":"Royal University of Fine Arts","contributor_kh":"សាកលវិទ្យាល័យភូមិន្ទវិចិត្រសិល្បៈ","place_en":"Siem Reap, Cambodia","place_kh":"ខេត្តសៀមរាប ប្រទេសកម្ពុជា","youtube_url":"https://www.youtube.com/results?search_query=Pinpeat%20Ensemble%20Khmer%20music","youtube_id":null,"tags":["instrument","Khmer music","Siem Reap"],"status":"published"}, 
 {"id":"f5e4d187-4192-4ac2-bf33-53fa7cd819d3","created_at":"2026-09-25T02:21:36.989708+00:00","owner":"c1ebb680-6833-48fe-b1cd-d7c9b87f9a16","title_en":"Roneat Ek","title_kh":"រនាតឯក","image":"/images/RoneatEk.jpg","type":"instrument","description_en":"A high-pitched wooden xylophone with twenty-one bamboo keys, and the lead instrument of the pinpeat orchestra. Its player carries the melody and sets the tempo for the rest of the ensemble.","description_kh":"រនាតឯកជាឧបករណ៍វាយធ្វើពីឈើ មានបន្ទះឫស្សីចំនួនម្ភៃមួយ និងជាឧបករណ៍នាំមុខក្នុងវង់ពិណពាទ្យ។ អ្នកលេងរនាតឯកជាអ្នកកាន់បទភ្លេង និងកំណត់ចង្វាក់សម្រាប់វង់ទាំងមូល។","contributor_en":"So Savoeun","contributor_kh":"សូ សាវឿន","place_en":"Battambang, Cambodia","place_kh":"ខេត្តបាត់ដំបង ប្រទេសកម្ពុជា","youtube_url":"https://www.youtube.com/results?search_query=Roneat%20Ek%20Khmer%20music","youtube_id":null,"tags":["instrument","Khmer music","Battambang"],"status":"published"}, 
 {"id":"7d483c1b-89a8-40c0-9c67-c4780078fc0e","created_at":"2026-09-25T02:21:36.989708+00:00","owner":"c1ebb680-6833-48fe-b1cd-d7c9b87f9a16","title_en":"Skor Thom","title_kh":"ស្គរធំ","image":"/images/SkorThom.jpg","type":"instrument","description_en":"A pair of large barrel drums struck with mallets, providing the deep heartbeat of the pinpeat orchestra and royal ceremonies. The two drums are tuned slightly apart so their tones vibrate against each other.","description_kh":"ស្គរធំជាគូស្គររាងធុងធំៗ វាយដោយដំបងស្គរ បង្កើតសំឡេងជ្រៅដូចចង្វាក់បេះដូងនៃវង់ពិណពាទ្យ និងព្រះរាជពិធី។ ស្គរទាំងពីរត្រូវបានសម្រួលសំឡេងឱ្យខុសគ្នាបន្តិច ដើម្បីឱ្យសំឡេងរបស់វាញ័រឆ្លើយតបគ្នា។","contributor_en":"Nop Monin","contributor_kh":"នព មុនីន","place_en":"Phnom Penh, Cambodia","place_kh":"រាជធានីភ្នំពេញ ប្រទេសកម្ពុជា","youtube_url":"https://www.youtube.com/results?search_query=Skor%20Thom%20Khmer%20music","youtube_id":null,"tags":["instrument","Khmer music","Phnom Penh"],"status":"published"}, 
 {"id":"15551d9a-4bdc-4e3d-8654-61f063f04b5d","created_at":"2026-09-25T02:21:36.989708+00:00","owner":"c1ebb680-6833-48fe-b1cd-d7c9b87f9a16","title_en":"Kong Vong Thom","title_kh":"គងវង់ធំ","image":"/images/KongVongThom.jpg","type":"instrument","description_en":"A circular rack of sixteen tuned gongs that the player circles while striking with soft mallets. It carries the low melody of the pinpeat ensemble and is the larger, older sibling of the kong toch.","description_kh":"គងវង់ធំជាគងចំនួនដប់ប្រាំមួយដែលរៀបជារង្វង់ ហើយអ្នកលេងដើរជុំវិញវាយដោយដំបងទន់។ វាដើរបទភ្លេងសំឡេងទាបរបស់វង់ពិណពាទ្យ និងជាបងប្អូនធំចាស់ជាងគេរបស់គងតូច។","contributor_en":"Ouk Samnang","contributor_kh":"អ៊ុក សំណាង","place_en":"Siem Reap, Cambodia","place_kh":"ខេត្តសៀមរាប ប្រទេសកម្ពុជា","youtube_url":"https://www.youtube.com/results?search_query=Kong%20Vong%20Thom%20Khmer%20music","youtube_id":null,"tags":["instrument","Khmer music","Siem Reap"],"status":"published"}, 
 {"id":"94d76c49-2793-4484-87f0-7777cb003dac","created_at":"2026-09-25T02:21:36.989708+00:00","owner":"c1ebb680-6833-48fe-b1cd-d7c9b87f9a16","title_en":"Tro","title_kh":"ទ្រ","image":"/images/Tro.jpg","type":"instrument","description_en":"A family of bowed stringed instruments — the tro sau toch, tro sau thom, tro ou, and tro che — whose silk strings sing in the mohori and arak ensembles. Skilled players bend the notes between pitches, imitating the human voice.","description_kh":"ទ្រជាក្រុមឧបករណ៍ខ្សែប្រើធ្នូ រួមមានទ្រសោតូច ទ្រសោធំ ទ្រអ៊ូ និងទ្រឆេ ដែលខ្សរសូត្ររបស់វាបន្លឺសំឡេងក្នុងវង់មហោរី និងអារក្ស។ អ្នកលេងជំនាញអាចបត់សំឡេងរវាងកម្ពស់សំឡេង ដើម្បីធ្វើត្រាប់តាមសំឡេងមនុស្ស។","contributor_en":"Chea Sreyneang","contributor_kh":"ជា ស្រីនាង","place_en":"Kandal, Cambodia","place_kh":"ខេត្តកណ្តាល ប្រទេសកម្ពុជា","youtube_url":"https://www.youtube.com/results?search_query=Tro%20Khmer%20music","youtube_id":null,"tags":["instrument","Khmer music","Kandal"],"status":"published"}, 
 {"id":"c3afd3ae-92ba-452c-946e-2a8981c5c3d5","created_at":"2026-09-25T02:21:36.989708+00:00","owner":"c1ebb680-6833-48fe-b1cd-d7c9b87f9a16","title_en":"Kansaeng Kraham","title_kh":"កន្សែងក្រហម","image":"/images/KansaengKraham.jpg","type":"song","description_en":"A traditional Khmer song about a red scarf, often sung as a gentle love song expressing affection and remembrance.","description_kh":"កន្សែងក្រហមជាបទចម្រៀងប្រពៃណីខ្មែរ អំពីកន្សែងពណ៌ក្រហម ដែលច្រៀងបែបបទស្នេហាដ៏ទន់ភ្លន់ ដើម្បីបង្ហាញសេចក្តីស្រឡាញ់ និងការនឹករឭក។","contributor_en":"Ros Sopheap","contributor_kh":"រស់ សុភ័ព្ទ","place_en":"Kampong Cham, Cambodia","place_kh":"ខេត្តកំពង់ចាម ប្រទេសកម្ពុជា","youtube_url":"https://www.youtube.com/results?search_query=Kansaeng%20Kraham%20Khmer%20music","youtube_id":null,"tags":["song","Khmer music","Kampong Cham"],"status":"published"}, 
 {"id":"0f7930f9-6999-4192-ac84-246ba6258146","created_at":"2026-09-25T02:21:36.989708+00:00","owner":"c1ebb680-6833-48fe-b1cd-d7c9b87f9a16","title_en":"Baykhon","title_kh":"បាយខុន","image":"/images/Baykhon.jpg","type":"song","description_en":"A traditional Khmer song associated with the Baykhon wedding blessing ceremony. It is performed to offer good wishes and bring happiness to the newly married couple.","description_kh":"បាយខុនជាបទចម្រៀងប្រពៃណីខ្មែរ ដែលពាក់ព័ន្ធនឹងពិធីសំពះផ្ទឹមក្នុងមង្គលការ។ បទនេះប្រគំដើម្បីជូនពរ និងនាំសុភមង្គលដល់គូស្វាមីភរិយាថ្មី។","contributor_en":"Bun Rany","contributor_kh":"ប៊ុន រ៉ានី","place_en":"Takeo, Cambodia","place_kh":"ខេត្តតាកែវ ប្រទេសកម្ពុជា","youtube_url":"https://www.youtube.com/results?search_query=Baykhon%20Khmer%20music","youtube_id":null,"tags":["song","Khmer music","Takeo"],"status":"published"}, 
 {"id":"28da014a-b1fe-4833-9070-671c981e41db","created_at":"2026-09-25T02:21:36.989708+00:00","owner":"c1ebb680-6833-48fe-b1cd-d7c9b87f9a16","title_en":"Pleng Kar","title_kh":"ភ្លេងការ","image":"/images/PlengKar.jpg","type":"song","description_en":"The traditional Khmer wedding music repertoire performed through every stage of the ceremony, from the groom''s procession to the final blessing. Passed down by village wedding ensembles, it is one of the most recognizable sounds of Khmer celebration.","description_kh":"ភ្លេងការជាសំណុំបទភ្លេងមង្គលការខ្មែរ ដែលប្រគំគ្រប់ដំណាក់កាលនៃពិធី ចាប់ពីដង្ហែរកូនកំលោះរហូតដល់ពិធីជូនពរចុងក្រោយ។ បទភ្លេងនេះត្រូវបានបន្តពីវង់ភ្លេងការតាមភូមិ និងជាសំឡេងមួយដែលគេស្គាល់ច្បាស់បំផុតនៃការអបអររបស់ខ្មែរ។","contributor_en":"Traditional Khmer wedding ensembles","contributor_kh":"វង់ភ្លេងការខ្មែរប្រពៃណី","place_en":"Kandal, Cambodia","place_kh":"ខេត្តកណ្តាល ប្រទេសកម្ពុជា","youtube_url":"https://www.youtube.com/results?search_query=Pleng%20Kar%20Khmer%20music","youtube_id":null,"tags":["song","Khmer music","Kandal"],"status":"published"}, 
 {"id":"0f40b6a9-8091-4a03-ac9c-6ae02e93c4d1","created_at":"2026-09-25T02:21:36.989708+00:00","owner":"c1ebb680-6833-48fe-b1cd-d7c9b87f9a16","title_en":"Pleng Arak","title_kh":"ភ្លេងអារក្ស","image":"/images/PlengArak.png","type":"song","description_en":"The traditional healing repertoire played to call and honor spirits during Khmer ceremonies. Its hypnotic rhythms and chanted verses have accompanied ritual healing for generations.","description_kh":"ភ្លេងអារក្សជាសំណុំបទភ្លេងព្យាបាលបែបប្រពៃណី ដែលលេងដើម្បីហៅ និងគោរពវិញ្ញាណក្នុងពិធីខ្មែរ។ ចង្វាក់ដែលធ្វើឱ្យស្រមៃ និងទំនុកច្រៀងបែបសូត្ររបស់វាបានអមពិធីព្យាបាលតាមជំនឿជាច្រើនជំនាន់មកហើយ។","contributor_en":"Traditional arak musicians","contributor_kh":"អ្នកភ្លេងអារក្សប្រពៃណី","place_en":"Siem Reap, Cambodia","place_kh":"ខេត្តសៀមរាប ប្រទេសកម្ពុជា","youtube_url":"https://www.youtube.com/results?search_query=Pleng%20Arak%20Khmer%20music","youtube_id":null,"tags":["song","Khmer music","Siem Reap"],"status":"published"}, 
 {"id":"a6bef0bf-cf11-4442-81d3-f9fcc0a20087","created_at":"2026-09-25T02:21:36.989708+00:00","owner":"c1ebb680-6833-48fe-b1cd-d7c9b87f9a16","title_en":"Choun Por","title_kh":"ជូនពរ","image":"/images/ChonPor.png","type":"song","description_en":"The ceremonial music that welcomes the groom''s procession at the start of a Khmer wedding. Lively and joyful, it signals the beginning of the marriage rituals and sets the tone for the whole celebration.","description_kh":"ជូនពរជាបទភ្លេងពិធីដែលទទួលស្វាគមន៍ដង្ហែរកូនកំលោះនៅដើមពិធីមង្គលការខ្មែរ។ បទភ្លេងនេះមានភាពរស់រវើក និងរីករាយ ជាសញ្ញាបង្ហាញការចាប់ផ្តើមពិធីអាពាហ៍ពិពាហ៍ និងកំណត់បរិយាកាសសម្រាប់ការអបអរទាំងមូល។","contributor_en":"Khmer wedding musicians","contributor_kh":"អ្នកភ្លេងមង្គលការខ្មែរ","place_en":"Battambang, Cambodia","place_kh":"ខេត្តបាត់ដំបង ប្រទេសកម្ពុជា","youtube_url":"https://www.youtube.com/results?search_query=Choun%20Por%20Khmer%20music","youtube_id":null,"tags":["song","Khmer music","Battambang"],"status":"published"}, 
 {"id":"91c4b2f1-bf84-4062-8584-36321d01c042","created_at":"2026-09-25T02:21:36.989708+00:00","owner":"c1ebb680-6833-48fe-b1cd-d7c9b87f9a16","title_en":"Smot","title_kh":"ស្មូត","image":"/images/smot.jpg","type":"song","description_en":"Traditional Khmer Buddhist chanting repertoire, sung by monks and lay chanters at funerals and memorials. Its slow, meditative melodies carry the words of sacred texts and give voice to remembrance.","description_kh":"ស្មូតជាសំណុំបទសូត្រព្រះពុទ្ធសាសនាខ្មែរ ដែលព្រះសង្ឃ និងអ្នកសូត្រគ្រហស្ថសូត្រនៅពិធីបុណ្យសព និងពិធីរំឭកវិញ្ញាណក្ខន្ធ។ បទភ្លេងយឺត និងសមាធិរបស់វានាំពាក្យក្នុងគម្ពីរពិសិដ្ឋ និងបង្ហាញការចងចាំ។","contributor_en":"Buddhist monks and chanting masters","contributor_kh":"ព្រះសង្ឃ និងគ្រូស្មូត","place_en":"Phnom Penh, Cambodia","place_kh":"រាជធានីភ្នំពេញ ប្រទេសកម្ពុជា","youtube_url":"https://www.youtube.com/results?search_query=Smot%20Khmer%20music","youtube_id":null,"tags":["song","Khmer music","Phnom Penh"],"status":"published"}, 
 {"id":"efd4e004-0d91-41ed-9f0c-4d0e0eb61b6e","created_at":"2026-11-08T12:31:20.783437+00:00","owner":"7f4a8979-b9b9-405d-a0ce-5c109fa9cee3","title_en":"Skor Daey","title_kh":"ស្គរដៃ","image":"https://mdyezaznvhettynjeodb.supabase.co/storage/v1/object/public/photos/7f4a8979-b9b9-405d-a0ce-5c109fa9cee3/c4524f35-1fe1-45ff-b4f0-006cd8017083.jpg","type":"instrument","description_en":"Skor Daey (ស្គរដៃ) is a traditional Cambodian musical instrument that has been an important part of Khmer music and cultural heritage for generations. It is a small, goblet-shaped hand drum traditionally made from wood or clay, with animal skin stretched over its opening.","description_kh":"ស្គរដៃ គឺជាឧបករណ៍តន្ត្រីបុរាណខ្មែរមួយប្រភេទ ដែលមានតួនាទីសំខាន់ក្នុងវិស័យតន្ត្រីប្រពៃណី និងវប្បធម៌ខ្មែរ តាំងពីបុរាណកាលមក។ ស្គរដៃមានរាងស្រដៀងនឹងពែង ដែលជាទូទៅផលិតពីឈើ ឬដីឥដ្ឋ ហើយផ្នែកខាងលើត្រូវបានគ្របដោយស្បែកសត្វ ដើម្បីបង្កើតសំឡេងនៅពេលវាយ។","contributor_en":"Sien Tatt","contributor_kh":"សៀន តាត់","place_en":"Siem Reap","place_kh":"សៀមរាប","youtube_url":"https://www.youtube.com/watch?v=FUr42kShUzU","youtube_id":null,"tags":null,"status":"published"}]');

insert into public.reviewers (user_id) overriding system value select user_id from json_populate_recordset(null::public.reviewers, '[{"user_id":"202f1adc-dd04-4fed-b5e4-8d0b78185c94"}]');

alter table public.entries add constraint entries_type_check CHECK ((type = ANY (ARRAY['song'::text, 'instrument'::text]))) NOT VALID;
alter table public.entries add constraint entries_title_required CHECK (((title_en ~ '[^[:space:]]'::text) OR (title_kh ~ '[^[:space:]]'::text))) NOT VALID;
alter table public.entries add constraint entries_description_required CHECK (((description_en ~ '[^[:space:]]'::text) OR (description_kh ~ '[^[:space:]]'::text))) NOT VALID;
alter table public.entries add constraint entries_contributor_required CHECK (((contributor_en ~ '[^[:space:]]'::text) OR (contributor_kh ~ '[^[:space:]]'::text))) NOT VALID;
alter table public.entries add constraint entries_place_required CHECK (((place_en ~ '[^[:space:]]'::text) OR (place_kh ~ '[^[:space:]]'::text))) NOT VALID;
alter table public.entries add constraint entries_photo_required CHECK (((image IS NOT NULL) AND (image ~ '[^[:space:]]'::text))) NOT VALID;
alter table public.entries add constraint entries_status_check CHECK ((status = ANY (ARRAY['pending'::text, 'published'::text, 'returned'::text]))) NOT VALID;
alter table public.entries add constraint entries_owner_fkey FOREIGN KEY (owner) REFERENCES auth.users(id) NOT VALID;
alter table public.reviewers add constraint reviewers_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) NOT VALID;

alter table public.entries enable row level security;
alter table public.reviewers enable row level security;

drop policy if exists "anyone can read published entries" on public.entries;
create policy "anyone can read published entries" on public.entries as PERMISSIVE for SELECT to public
  using (((status = 'published'::text) OR (( SELECT auth.uid() AS uid) = owner) OR ( SELECT is_reviewer() AS is_reviewer)));

drop policy if exists entries_delete_owner_allow on public.entries;
create policy entries_delete_owner_allow on public.entries as PERMISSIVE for DELETE to authenticated
  using ((( SELECT auth.uid() AS uid) = owner));

drop policy if exists entries_delete_owner_guard on public.entries;
create policy entries_delete_owner_guard on public.entries as RESTRICTIVE for DELETE to public
  using (((( SELECT auth.uid() AS uid) = owner) OR ( SELECT is_reviewer() AS is_reviewer)));

drop policy if exists entries_delete_reviewer_allow on public.entries;
create policy entries_delete_reviewer_allow on public.entries as PERMISSIVE for DELETE to authenticated
  using (( SELECT is_reviewer() AS is_reviewer));

drop policy if exists entries_edit_owner_guard on public.entries;
create policy entries_edit_owner_guard on public.entries as RESTRICTIVE for UPDATE to public
  using ((( SELECT auth.uid() AS uid) = owner))
  with check ((( SELECT auth.uid() AS uid) = owner));

drop policy if exists "owners add their own entries" on public.entries;
create policy "owners add their own entries" on public.entries as PERMISSIVE for INSERT to authenticated
  with check (((( SELECT auth.uid() AS uid) = owner) AND (status = 'pending'::text)));

drop policy if exists "owners delete their own entries" on public.entries;
create policy "owners delete their own entries" on public.entries as PERMISSIVE for DELETE to authenticated
  using ((( SELECT auth.uid() AS uid) = owner));

drop policy if exists "owners edit their own entries" on public.entries;
create policy "owners edit their own entries" on public.entries as PERMISSIVE for UPDATE to authenticated
  using ((( SELECT auth.uid() AS uid) = owner))
  with check (((( SELECT auth.uid() AS uid) = owner) AND ((status = 'pending'::text) OR ( SELECT is_reviewer() AS is_reviewer))));

drop policy if exists "Authenticated users can upload photos 1io9m69_0" on storage.objects;
create policy "Authenticated users can upload photos 1io9m69_0" on storage.objects as PERMISSIVE for INSERT to authenticated
  with check ((bucket_id = 'photos'::text));

drop policy if exists photos_owner_cleanup_delete on storage.objects;
create policy photos_owner_cleanup_delete on storage.objects as PERMISSIVE for DELETE to authenticated
  using (((bucket_id = 'photos'::text) AND ((storage.foldername(name))[1] = (( SELECT auth.uid() AS uid))::text)));

drop policy if exists photos_owner_cleanup_guard on storage.objects;
create policy photos_owner_cleanup_guard on storage.objects as RESTRICTIVE for DELETE to public
  using (((bucket_id <> 'photos'::text) OR ((((storage.foldername(name))[1] = (( SELECT auth.uid() AS uid))::text) OR ( SELECT is_reviewer() AS is_reviewer)) AND (NOT (EXISTS ( SELECT 1
   FROM entries entry
  WHERE (strpos(entry.image, ('/storage/v1/object/public/photos/'::text || objects.name)) > 0)))))));

drop policy if exists photos_owner_cleanup_select on storage.objects;
create policy photos_owner_cleanup_select on storage.objects as PERMISSIVE for SELECT to authenticated
  using (((bucket_id = 'photos'::text) AND ((storage.foldername(name))[1] = (( SELECT auth.uid() AS uid))::text)));

drop policy if exists photos_owner_folder_insert_guard on storage.objects;
create policy photos_owner_folder_insert_guard on storage.objects as RESTRICTIVE for INSERT to public
  with check (((bucket_id <> 'photos'::text) OR ((storage.foldername(name))[1] = (( SELECT auth.uid() AS uid))::text)));

drop policy if exists photos_reviewer_cleanup_delete on storage.objects;
create policy photos_reviewer_cleanup_delete on storage.objects as PERMISSIVE for DELETE to authenticated
  using (((bucket_id = 'photos'::text) AND ( SELECT is_reviewer() AS is_reviewer)));

drop policy if exists photos_reviewer_cleanup_select on storage.objects;
create policy photos_reviewer_cleanup_select on storage.objects as PERMISSIVE for SELECT to authenticated
  using (((bucket_id = 'photos'::text) AND ( SELECT is_reviewer() AS is_reviewer)));

revoke all on table public.entries from anon, authenticated;
grant insert, maintain, references, select, trigger, truncate on table public.entries to anon;
grant delete, insert, maintain, references, select, trigger, truncate, update on table public.entries to authenticated;
revoke all on table public.reviewers from anon, authenticated;
grant delete, insert, maintain, references, select, trigger, truncate, update on table public.reviewers to anon;
grant delete, insert, maintain, references, select, trigger, truncate, update on table public.reviewers to authenticated;

revoke all on function rls_auto_enable() from public, anon, authenticated;
grant execute on function rls_auto_enable() to public;
grant execute on function rls_auto_enable() to anon;
grant execute on function rls_auto_enable() to authenticated;
revoke all on function is_reviewer() from public, anon, authenticated;
grant execute on function is_reviewer() to public;
grant execute on function is_reviewer() to anon;
grant execute on function is_reviewer() to authenticated;
revoke all on function review_entry(uuid,text) from public, anon, authenticated;
grant execute on function review_entry(uuid,text) to authenticated;

commit;
