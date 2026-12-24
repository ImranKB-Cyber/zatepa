const fs=require('fs');const {Pool}=require('pg');
const pool=new Pool({connectionString:process.env.DATABASE_URL,ssl:{rejectUnauthorized:false}});
(async()=>{await pool.query(fs.readFileSync(__dirname+'/schema.sql','utf8'));
const e=process.env.MAIN_ADMIN_EMAIL,p=process.env.MAIN_ADMIN_PASSWORD;
if(e&&p){const h=await require('bcryptjs').hash(p,10);
await pool.query("INSERT INTO admins(name,email,password_hash,is_main,role) VALUES('Main Admin',$1,$2,true,'super_admin') ON CONFLICT(email) DO UPDATE SET is_main=true,role='super_admin'",[e,h]);}
console.log('migrated');process.exit(0)})();
