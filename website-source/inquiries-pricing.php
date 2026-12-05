<?php
require_once __DIR__.'/config.php';
if(!isLoggedIn()||!isAdmin()){http_response_code(403);exit('دسترسی غیرمجاز');}
$services=[
'vehicle_fines'=>['خودرویی','استعلام خلافی خودرو',32000],
'active_plate'=>['خودرویی','استعلام پلاک فعال',32000],
'comprehensive_vehicle'=>['خودرویی','استعلام جامع وضعیت خودرو',85000],
'license_negative_score'=>['خودرویی','استعلام نمره منفی گواهینامه',32000],
'third_party_history'=>['خودرویی','استعلام سوابق بیمه شخص ثالث',15000],
'periodic_service'=>['رایگان','سرویس دوره‌ای خودرو',0],
'plate_appointment'=>['رایگان','نوبت‌دهی تعویض پلاک',0],
'daily_car_price'=>['رایگان','قیمت روز خودرو',0],
'bank_card'=>['بانکی','استعلام کارت بانکی',5000],
'iban'=>['بانکی','استعلام شماره شبا',5000],
'sayad_check'=>['بانکی','استعلام چک صیادی',10000],
'returned_check'=>['بانکی','استعلام چک برگشتی',15000],
'card_to_iban'=>['بانکی','تبدیل کارت بانکی به شبا',5000],
'card_to_account'=>['بانکی','تبدیل کارت بانکی به حساب',5000],
'civil_identity_v2'=>['هویتی','استعلام هویت ثبت احوال نسخه ۲',20000],
'mobile_national_code'=>['هویتی','استعلام شماره موبایل با کد ملی',8000]];
$notice='';
function persistPricingSetting(PDO $db, string $key, string $value): void {
 $check=$db->prepare('SELECT 1 FROM settings WHERE setting_key=? LIMIT 1');
 $check->execute([$key]);
 if($check->fetchColumn()){
  // Update all duplicates left by older settings tables without a unique key.
  $update=$db->prepare('UPDATE settings SET setting_value=? WHERE setting_key=?');
  $update->execute([$value,$key]);
 }else{
  $insert=$db->prepare('INSERT INTO settings(setting_key,setting_value) VALUES(?,?)');
  $insert->execute([$key,$value]);
 }
}
if($_SERVER['REQUEST_METHOD']==='POST'){
 try{
  $values=[];
  foreach($services as $id=>$item){
   $v=filter_var($_POST[$id]??null,FILTER_VALIDATE_INT);
   if($v===false||$v<0)throw new RuntimeException('مبلغ یکی از استعلام‌ها نامعتبر است.');
   $values['inquiry_price_'.$id]=(string)$v;
  }
  $contract=filter_var($_POST['sale_contract_price']??null,FILTER_VALIDATE_INT);
  if($contract===false||$contract<0)throw new RuntimeException('مبلغ مبایعه‌نامه نامعتبر است.');

  $pricingDb=$GLOBALS['db']??null;
  if(!$pricingDb instanceof PDO && function_exists('getDB'))$pricingDb=getDB();
  if(!$pricingDb instanceof PDO)throw new RuntimeException('اتصال پایگاه داده در دسترس نیست.');

  $pricingDb->beginTransaction();
  foreach($values as $key=>$value)persistPricingSetting($pricingDb,$key,$value);
  persistPricingSetting($pricingDb,'sale_contract_price',(string)$contract);
  $pricingDb->commit();

  $saved=(int)getSetting('sale_contract_price','0');
  if($saved!==(int)$contract)throw new RuntimeException('ذخیره مبلغ مبایعه‌نامه تأیید نشد؛ اتصال تنظیمات را بررسی کنید.');
  $notice='قیمت‌ها با موفقیت ذخیره و تأیید شدند.';
 }catch(Throwable $e){
  if(isset($pricingDb)&&$pricingDb instanceof PDO&&$pricingDb->inTransaction())$pricingDb->rollBack();
  error_log('inquiries-pricing save failed: '.$e->getMessage());
  $notice=$e->getMessage();
 }
}
function priceVal($id,$default){return (int)getSetting('inquiry_price_'.$id,(string)$default);}
?><!doctype html><html lang="fa" dir="rtl"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>مدیریت قیمت استعلام‌ها</title><link rel="stylesheet" href="style.css"><style>
body{font-family:Tahoma,Arial;background:#f3f6fb;color:#172033;margin:0;padding:24px}.wrap{max-width:1000px;margin:auto}.hero{background:linear-gradient(130deg,#142c4d,#176b68);color:white;border-radius:22px;padding:26px;margin-bottom:20px}.hero h1{margin:0 0 8px;font-size:23px}.hero p{margin:0;opacity:.82;font-size:13px}.group{background:#fff;border:1px solid #e6ebf2;border-radius:18px;padding:18px;margin:16px 0}.group h2{font-size:16px;margin:0 0 14px}.grid{display:grid;grid-template-columns:repeat(auto-fit,minmax(240px,1fr));gap:12px}.field{border:1px solid #e5eaf1;border-radius:13px;padding:12px}.field label{display:block;font-size:13px;font-weight:700;margin-bottom:8px}.field input{width:100%;border:1px solid #dce3ed;border-radius:9px;padding:11px;font-size:15px;box-sizing:border-box}.hint{font-size:11px;color:#7a8798;margin-top:6px}.save{background:#126b66;color:white;border:0;border-radius:12px;padding:14px 28px;font-size:14px;font-weight:bold;cursor:pointer}.notice{padding:12px;border-radius:10px;background:#e8f7ef;color:#17633b;margin-bottom:12px}
</style></head><body><main class="wrap"><header class="hero"><h1>مدیریت قیمت استعلام‌ها</h1><p>قیمت‌ها به تومان ذخیره می‌شوند و مبلغ معتبر همیشه از سمت سرور خوانده می‌شود.</p></header><?php if($notice):?><div class="notice"><?=htmlspecialchars($notice,ENT_QUOTES,'UTF-8')?></div><?php endif;?><form method="post"><?php foreach(['خودرویی','بانکی','هویتی','رایگان'] as $category):?><section class="group"><h2><?=htmlspecialchars($category)?></h2><div class="grid"><?php foreach($services as $id=>$item):if($item[0]!==$category)continue;?><div class="field"><label><?=htmlspecialchars($item[1])?></label><input type="number" min="0" step="1000" name="<?=htmlspecialchars($id)?>" value="<?=priceVal($id,$item[2])?>" required><div class="hint">مبلغ به تومان</div></div><?php endforeach;?></div></section><?php endforeach;?><section class="group"><h2>مبایعه‌نامه</h2><div class="field"><label>هزینه ثبت مبایعه‌نامه</label><input type="number" min="0" step="1000" name="sale_contract_price" value="<?= (int)getSetting('sale_contract_price','0')?>" required><div class="hint">این مقدار در پرداخت مبایعه‌نامه از کیف پول کسر می‌شود.</div></div></section><button class="save" type="submit">ذخیره همه قیمت‌ها</button> <a href="dashboard.php" style="margin-right:12px;color:#176b68">بازگشت به داشبورد</a></form></main></body></html>