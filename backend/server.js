const express=require('express'),cors=require('cors'),{Pool}=require('pg'),bcrypt=require('bcryptjs'),jwt=require('jsonwebtoken');
const pool=new Pool({connectionString:process.env.DATABASE_URL,ssl:{rejectUnauthorized:false}});
const SECRET=process.env.JWT_SECRET||'change-me';
let fcm=null;
try{if(process.env.FIREBASE_SERVICE_ACCOUNT){const a=require('firebase-admin');
a.initializeApp({credential:a.credential.cert(JSON.parse(process.env.FIREBASE_SERVICE_ACCOUNT))});fcm=a.messaging();}}catch(e){console.log('FCM off')}
const app=express();app.use(cors());app.use(express.json({limit:'5mb'}));
const q=(t,p)=>pool.query(t,p);
const wrap=f=>(req,res)=>f(req,res).catch(e=>{console.error(e);res.status(500).json({error:'Kuna tatizo, jaribu tena'})});
const audit=async(req,action,entityType,entityId,details={})=>{
  await q(`INSERT INTO audit_logs(actor_id,actor_role,action,entity_type,entity_id,details)
    VALUES($1,$2,$3,$4,$5,$6)`,
    [req.user?.id||null,req.user?.role||null,action,entityType,String(entityId||''),details]);
};

async function notify(type,id,title,body){
  await q('INSERT INTO notifications(recipient_type,recipient_id,title,body) VALUES($1,$2,$3,$4)',[type,id,title,body]);
  if(!fcm)return;
  const tbl={admin:'admins',delivery:'delivery_people',customer:'customers'}[type];
  const r=await q(`SELECT fcm_token FROM ${tbl} WHERE id=$1`,[id]);
  if(r.rows[0]?.fcm_token) fcm.send({token:r.rows[0].fcm_token,notification:{title,body}}).catch(()=>{});
}
const auth=(roles)=>(req,res,next)=>{try{const u=jwt.verify((req.headers.authorization||'').replace('Bearer ',''),SECRET);
 if(roles&&!roles.includes(u.role))return res.status(403).json({error:'Hairuhusiwi'});req.user=u;next()}catch{res.status(401).json({error:'Ingia tena'})}};

// One login for admin and delivery: identifier is email (admin) or phone (delivery); role is detected.
app.post('/auth/login',wrap(async(req,res)=>{
  const {identifier,password}=req.body;
  let r=await q('SELECT * FROM admins WHERE lower(email)=lower($1)',[identifier]);let role;
  if(!r.rows[0]){r=await q('SELECT * FROM delivery_people WHERE phone=$1',[identifier]);role='delivery';}
  else role=r.rows[0].role||(r.rows[0].is_main?'super_admin':'admin');
  const u=r.rows[0];
  if(!u||!(await bcrypt.compare(password,u.password_hash)))return res.status(401).json({error:'Taarifa si sahihi'});
  const token=jwt.sign({id:u.id,role,is_main:!!u.is_main,region:u.region,districts:u.districts||[u.district]},SECRET,{expiresIn:'30d'});
  res.json({token,role,name:u.name,is_main:!!u.is_main});}));
app.post('/me/fcm',auth(),wrap(async(req,res)=>{
  const tbl={admin:'admins',delivery:'delivery_people',customer:'customers'}[req.user.role];
  await q(`UPDATE ${tbl} SET fcm_token=$1 WHERE id=$2`,[req.body.token,req.user.id]);res.json({ok:true})}));

// Customer (simple phone-based sign in; Google auth UI only for now)
app.post('/customer/session',wrap(async(req,res)=>{
  const {phone,name,region,district,ward}=req.body;
  const r=await q(`INSERT INTO customers(phone,name,region,district,ward) VALUES($1,$2,$3,$4,$5)
   ON CONFLICT(phone) DO UPDATE SET name=COALESCE($2,customers.name),region=$3,district=$4,ward=COALESCE($5,customers.ward) RETURNING *`,[phone,name,region,district,ward]);
  const c=r.rows[0];res.json({token:jwt.sign({id:c.id,role:'customer'},SECRET,{expiresIn:'90d'}),customer:c})}));

// Products
app.get('/products',wrap(async(req,res)=>{
  const {district,sort}=req.query;
  const r=await q(`SELECT * FROM products WHERE active AND ($1::text IS NULL OR cardinality(districts)=0 OR $1=ANY(districts))
   ORDER BY ${sort==='trending'?'order_count':'avg_rating'} DESC, rating_count DESC`,[district||null]);res.json(r.rows)}));
app.post('/products',auth(['admin','super_admin']),wrap(async(req,res)=>{
  const p=req.body;const r=await q(`INSERT INTO products(name,description,includes,retail_price,wholesale_price,image_url,is_personal_item,regions,districts)
   VALUES($1,$2,$3,$4,$5,$6,$7,$8,$9) RETURNING *`,[p.name,p.description,p.includes,p.retail_price,p.wholesale_price,p.image_url,!!p.is_personal_item,p.regions||[],p.districts||[]]);
  res.json(r.rows[0])}));
app.delete('/products/:id',auth(['admin','super_admin']),wrap(async(req,res)=>{await q('UPDATE products SET active=false WHERE id=$1',[req.params.id]);res.json({ok:true})}));

// Orders
app.post('/orders',auth(['customer']),wrap(async(req,res)=>{
  const {items,price_mode,region,district,ward,address_note}=req.body;
  const ids=items.map(i=>i.product_id);
  const pr=(await q('SELECT id,retail_price,wholesale_price FROM products WHERE id=ANY($1)',[ids])).rows;
  let total=0;const lines=items.map(i=>{const p=pr.find(x=>x.id===i.product_id);
    const unit=price_mode==='wholesale'&&p.wholesale_price?p.wholesale_price:p.retail_price;total+=unit*i.qty;return{...i,unit}});
  const o=(await q(`INSERT INTO orders(customer_id,region,district,ward,address_note,total,price_mode,payment_status,production_status)
    VALUES($1,$2,$3,$4,$5,$6,$7,'paid',NULL) RETURNING *`,[req.user.id,region,district,ward,address_note,total,price_mode||'retail'])).rows[0];
  for(const l of lines){await q('INSERT INTO order_items(order_id,product_id,qty,unit_price) VALUES($1,$2,$3,$4)',[o.id,l.product_id,l.qty,l.unit]);
    await q('UPDATE products SET order_count=order_count+$2 WHERE id=$1',[l.product_id,l.qty]);}
  await notify('customer',req.user.id,'Order yako imepokelewa','Tumepokea order yako. Tutakujulisha itakapoanza safari.');
  const admins=(await q('SELECT id FROM admins WHERE is_main OR (region=$1 AND $2=ANY(districts))',[region,district])).rows;
  for(const a of admins)await notify('admin',a.id,'Order mpya','Kuna order mpya kutoka '+ward+', '+district);
  res.json(o)}));
app.post('/orders/admin',auth(['sales','admin','super_admin']),wrap(async(req,res)=>{
  const {customer_name,customer_phone,region,district,ward,address_note,items,price_mode='retail'}=req.body;
  const hasText=value=>typeof value==='string'&&value.trim().length>0;
  if(!hasText(customer_name)||!hasText(customer_phone)||!hasText(region)||!hasText(district)||!hasText(ward)||
    (address_note!=null&&typeof address_note!=='string')||
    !Array.isArray(items)||items.length===0||!['retail','wholesale'].includes(price_mode)||
    items.some(i=>!i||typeof i.product_id!=='string'||!/^[0-9a-f]{8}-(?:[0-9a-f]{4}-){3}[0-9a-f]{12}$/i.test(i.product_id)||
      !Number.isInteger(i.qty)||i.qty<1))
    return res.status(400).json({error:'Jaza taarifa za mteja na bidhaa kwa usahihi'});
  if(!req.user.is_main&&(region.trim()!==req.user.region||!req.user.districts?.includes(district.trim())))
    return res.status(403).json({error:'Huruhusiwi kuweka order nje ya eneo lako'});

  const client=await pool.connect();
  try{
    await client.query('BEGIN');
    const customer=(await client.query(`INSERT INTO customers(phone,name,region,district,ward)
      VALUES($1,$2,$3,$4,$5) ON CONFLICT(phone) DO UPDATE SET name=EXCLUDED.name,region=EXCLUDED.region,
      district=EXCLUDED.district,ward=EXCLUDED.ward RETURNING id`,
      [customer_phone.trim(),customer_name.trim(),region.trim(),district.trim(),ward.trim()])).rows[0];
    const products=(await client.query('SELECT id,retail_price,wholesale_price FROM products WHERE id=ANY($1::uuid[]) AND active',
      [items.map(i=>i.product_id)])).rows;
    if(products.length!==new Set(items.map(i=>i.product_id)).size)
      throw Object.assign(new Error('Bidhaa moja au zaidi hazipatikani'),{statusCode:400});
    let total=0;
    const lines=items.map(i=>{
      const product=products.find(p=>p.id===i.product_id);
      const unit=price_mode==='wholesale'&&product.wholesale_price?product.wholesale_price:product.retail_price;
      total+=Number(unit)*Number(i.qty);
      return {product_id:i.product_id,qty:Number(i.qty),unit};
    });
    const order=(await client.query(`INSERT INTO orders(customer_id,region,district,ward,address_note,total,price_mode,payment_status,production_status)
      VALUES($1,$2,$3,$4,$5,$6,$7,'pending',NULL) RETURNING *`,
      [customer.id,region.trim(),district.trim(),ward.trim(),address_note?.trim()||null,total,price_mode])).rows[0];
    for(const line of lines){
      await client.query('INSERT INTO order_items(order_id,product_id,qty,unit_price) VALUES($1,$2,$3,$4)',
        [order.id,line.product_id,line.qty,line.unit]);
    }
    await client.query('COMMIT');
    await audit(req,'create','order',order.id,{customer_id:customer.id,total,items:lines});
    res.status(201).json(order);
  }catch(e){
    await client.query('ROLLBACK');
    if(e.statusCode)return res.status(e.statusCode).json({error:e.message});
    throw e;
  }finally{client.release()}
}));
app.put('/orders/:id/admin',auth(['sales','admin','super_admin']),wrap(async(req,res)=>{
  const {customer_name,customer_phone,region,district,ward,address_note,items,price_mode='retail'}=req.body;
  const current=(await q('SELECT * FROM orders WHERE id=$1',[req.params.id])).rows[0];
  if(!current)return res.status(404).json({error:'Order haipo'});
  if(!['placed','pending'].includes(current.status)||current.production_status!==null)return res.status(409).json({error:'Order tayari imeanza mchakato; haiwezi kuhaririwa'});
  if(!req.user.is_main&&
    (region!==req.user.region||!req.user.districts?.includes(district)))return res.status(403).json({error:'Huruhusiwi kuhariri order nje ya eneo lako'});
  const hasText=value=>typeof value==='string'&&value.trim().length>0;
  if(!hasText(customer_name)||!hasText(customer_phone)||!hasText(region)||!hasText(district)||!hasText(ward)||
    !['retail','wholesale'].includes(price_mode)||
    (address_note!=null&&typeof address_note!=='string')||
    items.some(i=>!i||typeof i.product_id!=='string'||
      !/^[0-9a-f]{8}-(?:[0-9a-f]{4}-){3}[0-9a-f]{12}$/i.test(i.product_id)))
    return res.status(400).json({error:'Taarifa za order si sahihi'});
  if(!Array.isArray(items)||items.length===0||items.some(i=>!Number.isInteger(i.qty)||i.qty<1))
    return res.status(400).json({error:'Taarifa za bidhaa hazijakamilika'});
  const client=await pool.connect();
  try{
    await client.query('BEGIN');
    await client.query(`UPDATE customers SET name=$2,phone=$3,region=$4,district=$5,ward=$6
      WHERE id=(SELECT customer_id FROM orders WHERE id=$1)`,
      [current.id,customer_name,customer_phone,region,district,ward]);
    await client.query(`UPDATE orders SET region=$2,district=$3,ward=$4,address_note=$5,price_mode=$6
      WHERE id=$1`,[current.id,region,district,ward,address_note||null,price_mode]);
    const products=(await client.query('SELECT id,retail_price,wholesale_price FROM products WHERE id=ANY($1::uuid[]) AND active',
      [items.map(i=>i.product_id)])).rows;
    if(products.length!==new Set(items.map(i=>i.product_id)).size)throw Object.assign(new Error('Bidhaa moja au zaidi hazipatikani'),{statusCode:400});
    let total=0;
    await client.query('DELETE FROM order_items WHERE order_id=$1',[current.id]);
    for(const i of items){
      const p=products.find(x=>x.id===i.product_id);
      const unit=price_mode==='wholesale'&&p.wholesale_price?p.wholesale_price:p.retail_price;
      total+=Number(unit)*Number(i.qty);
      await client.query('INSERT INTO order_items(order_id,product_id,qty,unit_price) VALUES($1,$2,$3,$4)',
        [current.id,i.product_id,i.qty,unit]);
    }
    await client.query('UPDATE orders SET total=$2 WHERE id=$1',[current.id,total]);
    await client.query('COMMIT');
    await audit(req,'edit','order',current.id,{before:{status:current.status,total:current.total},after:{total,items},customer_name,customer_phone});
    res.json({ok:true});
  }catch(e){
    await client.query('ROLLBACK');
    if(e.statusCode)return res.status(e.statusCode).json({error:e.message});
    throw e;
  }finally{client.release()}
}));
app.post('/orders/:id/send-to-production',auth(['sales','admin','super_admin']),wrap(async(req,res)=>{
  if(!req.user.is_main){
    const own=(await q('SELECT id FROM orders WHERE id=$1 AND region=$2 AND district=ANY($3)',
      [req.params.id,req.user.region,req.user.districts||[]])).rows[0];
    if(!own)return res.status(403).json({error:'Huruhusiwi kutuma order hii'});
  }
  const r=await q(`UPDATE orders SET status='pending',production_status='pending'
    WHERE id=$1 AND status IN ('placed','pending') AND production_status IS NULL RETURNING *`,[req.params.id]);
  if(!r.rows[0])return res.status(409).json({error:'Order tayari imeshaanza au haipo'});
  await audit(req,'send_to_production','order',req.params.id,{});
  res.json(r.rows[0]);
}));
app.post('/orders/:id/production-status',auth(['production','admin','super_admin']),wrap(async(req,res)=>{
  const {status}=req.body;
  if(!['pending','in_production','ready'].includes(status))return res.status(400).json({error:'Hali ya utengenezaji si sahihi'});
  const current=(await q('SELECT production_status FROM orders WHERE id=$1',[req.params.id])).rows[0];
  if(!current)return res.status(404).json({error:'Order haipo'});
  const nextStatus={pending:'in_production',in_production:'ready',ready:'ready'};
  if(req.user.role==='production'&&status!==current.production_status&&status!==nextStatus[current.production_status])
    return res.status(409).json({error:'Hali inaweza kusogea hatua moja mbele tu'});
  const r=await q(`UPDATE orders SET production_status=$2 WHERE id=$1 AND production_status IS NOT NULL
    AND status NOT IN ('dispatched','delivered') RETURNING *`,[req.params.id,status]);
  if(!r.rows[0])return res.status(404).json({error:'Order haipo au tayari imesafirishwa'});
  await audit(req,'update_production_status','order',req.params.id,{status});
  res.json(r.rows[0]);
}));
app.post('/orders/:id/batch-report',auth(['production','admin','super_admin']),wrap(async(req,res)=>{
  const {quantity,report}=req.body;
  if(!Number.isFinite(Number(quantity))||Number(quantity)<0)return res.status(400).json({error:'Idadi si sahihi'});
  const o=(await q('SELECT id FROM orders WHERE id=$1',[req.params.id])).rows[0];
  if(!o)return res.status(404).json({error:'Order haipo'});
  await q(`INSERT INTO batch_reports(order_id,quantity,report,actor_id,actor_role) VALUES($1,$2,$3,$4,$5)`,
    [req.params.id,Number(quantity),report||null,req.user.id,req.user.role]);
  await q('UPDATE orders SET batch_report=$2,produced_quantity=$3 WHERE id=$1',
    [req.params.id,report||null,Number(quantity)]);
  await audit(req,'add_batch_report','order',req.params.id,{quantity:Number(quantity),report});
  res.json({ok:true});
}));
app.get('/orders',auth(),wrap(async(req,res)=>{
  const u=req.user;let r;
  const base=`SELECT o.*,c.name customer_name,c.phone customer_phone,d.name delivery_name,
   (SELECT json_agg(json_build_object('name',p.name,'qty',oi.qty,'unit_price',oi.unit_price,'product_id',p.id)) FROM order_items oi JOIN products p ON p.id=oi.product_id WHERE oi.order_id=o.id) items
   FROM orders o LEFT JOIN customers c ON c.id=o.customer_id LEFT JOIN delivery_people d ON d.id=o.delivery_person_id`;
  if(u.role==='customer')r=await q(base+' WHERE o.customer_id=$1 ORDER BY o.created_at DESC',[u.id]);
  else if(u.role==='delivery')r=await q(base+" WHERE o.delivery_person_id=$1 AND o.status<>'delivered' ORDER BY o.created_at",[u.id]);
  else if(u.role==='production')r=await q(base+" WHERE o.production_status IS NOT NULL AND o.status NOT IN ('dispatched','delivered') ORDER BY o.created_at DESC");
  else if(u.role==='store')r=await q(base+" WHERE o.production_status='ready' OR o.status='dispatched' ORDER BY o.created_at DESC");
  else if(u.is_main)r=await q(base+' ORDER BY o.created_at DESC');
  else r=await q(base+' WHERE o.region=$1 AND o.district=ANY($2) ORDER BY o.created_at DESC',[u.region,u.districts]);
  res.json(r.rows)}));

// Delivery management (admin)
app.post('/delivery-people',auth(['admin','super_admin']),wrap(async(req,res)=>{
  const {name,phone,password,region,district}=req.body;
  const r=await q('INSERT INTO delivery_people(name,phone,password_hash,region,district) VALUES($1,$2,$3,$4,$5) RETURNING id,name,phone,is_free',
   [name,phone,await bcrypt.hash(password||phone,10),region,district]);res.json(r.rows[0])}));
app.get('/delivery-people',auth(['admin','super_admin']),wrap(async(req,res)=>{
  const r=await q('SELECT id,name,phone,is_free,region,district FROM delivery_people ORDER BY is_free DESC,name');res.json(r.rows)}));
// Assign one or many orders to a FREE delivery person
app.post('/orders/assign',auth(['admin','super_admin']),wrap(async(req,res)=>{
  const {order_ids,delivery_person_id}=req.body;
  const d=(await q('SELECT * FROM delivery_people WHERE id=$1',[delivery_person_id])).rows[0];
  if(!d||!d.is_free)return res.status(400).json({error:'Mtumaji huyu hayuko huru'});
  await q("UPDATE orders SET delivery_person_id=$1,status='assigned' WHERE id=ANY($2)",[delivery_person_id,order_ids]);
  await q('UPDATE delivery_people SET is_free=false WHERE id=$1',[delivery_person_id]);
  await notify('delivery',delivery_person_id,'Order mpya','kuna order mpya');
  const cs=(await q('SELECT customer_id FROM orders WHERE id=ANY($1)',[order_ids])).rows;
  for(const c of cs)await notify('customer',c.customer_id,'Order yako iko njiani','Mtumaji amepangiwa order yako.');
  res.json({ok:true})}));
app.post('/orders/:id/delivered',auth(['delivery']),wrap(async(req,res)=>{
  const o=(await q("UPDATE orders SET status='delivered',delivered_at=now() WHERE id=$1 AND delivery_person_id=$2 RETURNING *",[req.params.id,req.user.id])).rows[0];
  if(!o)return res.status(404).json({error:'Order haipo'});
  const left=(await q("SELECT count(*) FROM orders WHERE delivery_person_id=$1 AND status<>'delivered'",[req.user.id])).rows[0].count;
  if(+left===0)await q('UPDATE delivery_people SET is_free=true WHERE id=$1',[req.user.id]);
  await notify('customer',o.customer_id,'Asante kwa kuagiza','Order yako imefika. Asante kwa kuchagua ZATEPA.');
  const admins=(await q('SELECT id FROM admins WHERE is_main OR (region=$1 AND $2=ANY(districts))',[o.region,o.district])).rows;
  for(const a of admins)await notify('admin',a.id,'Imefikishwa','Order imefikishwa kwa mteja.');
  res.json({ok:true})}));

app.get('/stock',auth(['store','admin','super_admin']),wrap(async(req,res)=>{
  const r=await q(`SELECT p.id,p.name,p.retail_price,p.wholesale_price,
    COALESCE(s.quantity,0) quantity,s.updated_at
    FROM products p LEFT JOIN stock s ON s.product_id=p.id
    WHERE p.active ORDER BY p.name`);
  res.json(r.rows);
}));
app.post('/stock/:product_id/movement',auth(['store','admin','super_admin']),wrap(async(req,res)=>{
  const {quantity,movement_type,reason}=req.body;
  if(!Number.isFinite(Number(quantity))||Number(quantity)<=0||!['in','out','adjustment'].includes(movement_type))
    return res.status(400).json({error:'Taarifa za stock si sahihi'});
  const client=await pool.connect();
  try{
    await client.query('BEGIN');
    const product=(await client.query('SELECT id FROM products WHERE id=$1 AND active',[req.params.product_id])).rows[0];
    if(!product)throw Object.assign(new Error('Bidhaa haipatikani'),{statusCode:404});
    const stock=(await client.query(`INSERT INTO stock(product_id,quantity) VALUES($1,0)
      ON CONFLICT(product_id) DO UPDATE SET quantity=stock.quantity RETURNING quantity`,
      [req.params.product_id])).rows[0];
    const delta=movement_type==='out'?-Number(quantity):Number(quantity);
    const next=movement_type==='adjustment'?Number(quantity):Number(stock.quantity)+delta;
    if(next<0)throw Object.assign(new Error('Akiba haitoshi'),{statusCode:400});
    await client.query('UPDATE stock SET quantity=$2,updated_at=now() WHERE product_id=$1',
      [req.params.product_id,next]);
    await client.query(`INSERT INTO stock_movements(product_id,quantity,movement_type,reason,actor_id,actor_role)
      VALUES($1,$2,$3,$4,$5,$6)`,
      [req.params.product_id,movement_type==='adjustment'?next:quantity,movement_type,reason||null,req.user.id,req.user.role]);
    await client.query('COMMIT');
    await audit(req,'stock_movement','product',req.params.product_id,{quantity:Number(quantity),movement_type,reason,next_quantity:next});
    res.json({quantity:next});
  }catch(e){
    await client.query('ROLLBACK');
    if(e.statusCode)return res.status(e.statusCode).json({error:e.message});
    throw e;
  }finally{client.release()}
}));
app.post('/orders/:id/dispatched',auth(['store','admin','super_admin']),wrap(async(req,res)=>{
  const r=await q(`UPDATE orders SET status='dispatched',production_status='ready'
    WHERE id=$1 AND production_status='ready' RETURNING *`,[req.params.id]);
  if(!r.rows[0])return res.status(409).json({error:'Order haiko tayari kutumwa'});
  await audit(req,'dispatch','order',req.params.id,{status:'dispatched'});
  res.json(r.rows[0]);
}));

// Sub-admins (main admin only)
app.post('/admins',auth(['admin','super_admin']),wrap(async(req,res)=>{
  if(!req.user.is_main)return res.status(403).json({error:'Hairuhusiwi'});
  const {name,email,password,region,districts,role='admin'}=req.body;
  if(!['sales','production','store','admin','super_admin'].includes(role))return res.status(400).json({error:'Role si sahihi'});
  const r=await q('INSERT INTO admins(name,email,password_hash,region,districts,role,is_main) VALUES($1,$2,$3,$4,$5,$6,$7) RETURNING id,name,email,region,districts,role,is_main',
   [name,email,await bcrypt.hash(password,10),region,districts||[],role,role==='super_admin']);res.json(r.rows[0])}));
app.get('/admins',auth(['super_admin']),wrap(async(req,res)=>{
  const r=await q('SELECT id,name,email,region,districts,role,is_main,created_at FROM admins ORDER BY created_at DESC');
  res.json(r.rows)}));
app.put('/admins/:id/role',auth(['super_admin']),wrap(async(req,res)=>{
  const {role}=req.body;
  if(!['sales','production','store','admin','super_admin'].includes(role))return res.status(400).json({error:'Role si sahihi'});
  const r=await q(`UPDATE admins SET role=$2,is_main=$3 WHERE id=$1
    RETURNING id,name,email,region,districts,role,is_main`,[req.params.id,role,role==='super_admin']);
  if(!r.rows[0])return res.status(404).json({error:'Mfanyakazi hajapatikana'});
  await audit(req,'change_role','admin',req.params.id,{role});
  res.json(r.rows[0]);
}));
app.get('/audit-log',auth(['admin','super_admin']),wrap(async(req,res)=>{
  const r=await q(`SELECT l.*,a.name actor_name FROM audit_logs l
    LEFT JOIN admins a ON a.id=l.actor_id ORDER BY l.created_at DESC LIMIT 500`);
  res.json(r.rows);
}));

// Ratings, notifications, messages
app.post('/ratings',auth(['customer']),wrap(async(req,res)=>{
  const {product_id,stars}=req.body;
  await q(`INSERT INTO ratings(product_id,customer_id,stars) VALUES($1,$2,$3) ON CONFLICT(product_id,customer_id) DO UPDATE SET stars=$3`,[product_id,req.user.id,stars]);
  await q(`UPDATE products SET avg_rating=(SELECT avg(stars) FROM ratings WHERE product_id=$1),rating_count=(SELECT count(*) FROM ratings WHERE product_id=$1) WHERE id=$1`,[product_id]);
  res.json({ok:true})}));
app.get('/notifications',auth(),wrap(async(req,res)=>{
  res.json((await q('SELECT * FROM notifications WHERE recipient_type=$1 AND recipient_id=$2 ORDER BY created_at DESC LIMIT 50',[req.user.role,req.user.id])).rows)}));
app.get('/messages',auth(['customer']),wrap(async(req,res)=>{
  res.json((await q('SELECT * FROM messages WHERE customer_id=$1 ORDER BY created_at',[req.user.id])).rows)}));
app.post('/messages',auth(['customer']),wrap(async(req,res)=>{
  await q('INSERT INTO messages(customer_id,from_customer,body) VALUES($1,true,$2)',[req.user.id,req.body.body]);res.json({ok:true})}));
app.get('/health',(_,res)=>res.json({ok:true}));
app.listen(process.env.PORT||8080,()=>console.log('ZATEPA API up'));
