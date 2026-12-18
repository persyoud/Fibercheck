# ติดตั้ง FiberCheck ให้ทีมใช้ข้อมูลร่วมกัน

ระบบออนไลน์ใช้ Supabase สำหรับบัญชีทีม ฐานข้อมูล และรูปถ่ายหน้างาน ส่วน Netlify ใช้เผยแพร่หน้าเว็บ

## ติดตั้งใช้แบบออฟไลน์บนโทรศัพท์

FiberCheck มี manifest และ service worker สำหรับติดตั้งเป็นแอปและเก็บหน้าเว็บไว้ในเครื่อง การติดตั้งครั้งแรกต้องเปิด URL ผ่าน HTTPS ขณะออนไลน์ก่อน เพราะเบราว์เซอร์จำกัด service worker ไว้กับเว็บไซต์ที่ปลอดภัย; เปิดไฟล์ `index.html` โดยตรงจาก `file://` จะติดตั้งไม่ได้

หลังเผยแพร่โฟลเดอร์ `outputs` ผ่าน Netlify แล้ว:

- Android: เปิด URL ใน Chrome ขณะออนไลน์ → แตะ **ติดตั้งแอป** หรือเมนู ⋮ → **ติดตั้งแอป / เพิ่มลงในหน้าจอหลัก** → เปิดแอปหนึ่งครั้งให้โหลดไฟล์ครบ
- iPhone: เปิด URL ใน Safari ขณะออนไลน์ → แตะ **แชร์** → **เพิ่มไปยังหน้าจอโฮม** → เปิดแอปหนึ่งครั้ง
- จากนั้น FiberCheck จะเปิดหน้าและไฟล์ที่เก็บไว้ได้โดยไม่ใช้อินเทอร์เน็ต ข้อมูลยังบันทึกในเบราว์เซอร์ของโทรศัพท์เครื่องนั้นและไม่ซิงก์ไปเครื่องอื่น

## 1. สร้าง Supabase project ของบริษัท

1. ผู้ดูแลบริษัทสร้าง project ใน Supabase และเก็บบัญชีไว้กับบริษัท
2. เปิด SQL Editor แล้ววางและรันไฟล์ `supabase-schema.sql` ทั้งไฟล์
3. ไปที่ Authentication → Users แล้วเชิญอีเมลผู้ดูแลก่อน
4. เปิด SQL Editor แล้วรันคำสั่งนี้ โดยแทนอีเมลด้วยผู้ดูแลที่เชิญแล้ว:

```sql
insert into public.team_members (user_id, role)
select id, 'admin' from auth.users where email = 'admin@company.com'
on conflict (user_id) do update set role = 'admin';
```

5. เชิญผู้ตรวจคนอื่นจาก Authentication → Users แล้วเพิ่มแต่ละคนใน `team_members` โดยกำหนด `role` เป็น `inspector`:

```sql
insert into public.team_members (user_id, role)
select id, 'inspector' from auth.users where email = 'inspector@company.com'
on conflict (user_id) do nothing;
```

## 2. ใส่ข้อมูลเชื่อมต่อเว็บ

1. ใน Supabase เปิด Project Settings → API แล้วคัดลอก Project URL และ Publishable key (หรือ anon key รุ่นเดิม)
2. ใส่สองค่านั้นใน `cloud-config.js` ที่ `supabaseUrl` และ `supabaseAnonKey`
3. ห้ามใช้ `service_role` หรือ Secret key ในไฟล์เว็บ

## 3. เผยแพร่เว็บ

1. ลงชื่อเข้าใช้ Netlify ด้วยบัญชีที่บริษัทควบคุม
2. อัปโหลดโฟลเดอร์ `outputs` ผ่านหน้า Netlify Drop
3. คัดลอก URL ที่ Netlify สร้างให้ แล้วกลับไปที่ Supabase → Authentication → URL Configuration
4. ตั้ง Site URL และเพิ่ม URL เว็บนี้ใน Redirect URLs
5. เปิด URL เว็บ ทดสอบล็อกอิน แล้วให้ทีมใช้บัญชีที่ได้รับเชิญ

ตารางและรูปถูกจำกัดด้วย Row Level Security และต้องเป็นผู้ใช้ที่อยู่ใน `team_members` ก่อนจึงอ่านหรือแก้ไขได้ รูปถูกเก็บใน bucket แบบ private

## หมายเหตุ

- ข้อมูลใน cloud จะเริ่มจากชุดว่าง ข้อมูลที่บันทึกในเบราว์เซอร์เดิมไม่ได้ย้ายขึ้น cloud อัตโนมัติ
- Free plan ของ Supabase อาจพัก project เมื่อไม่มีการใช้งาน 1 สัปดาห์ เหมาะกับทดลองระบบ; ควรตรวจแผนและเงื่อนไขปัจจุบันก่อนใช้กับงานจริง
- เก็บบัญชีผู้ดูแลและสิทธิ์บริการไว้กับบริษัท และเชิญเฉพาะอีเมลทีมที่ต้องใช้งาน
