<?php
/**
 * Inquiry API module, included by website-source/api.php after session/auth setup.
 * All prices are server-side settings. Live NovinOne adapter handles documented services.
 */
declare(strict_types=1);
require_once __DIR__ . '/novinone_adapter.php';

function inquiry_json(array $data, int $status=200): void {
  http_response_code($status); header('Content-Type: application/json; charset=utf-8');
  echo json_encode($data, JSON_UNESCAPED_UNICODE|JSON_UNESCAPED_SLASHES); exit;
}
function inquiry_services(): array {
 return [
  ['id'=>'vehicle_fines','category'=>'خودرویی','title'=>'استعلام خلافی خودرو','price'=>32000,'fields'=>['plate_number','national_code']],
  ['id'=>'active_plate','category'=>'خودرویی','title'=>'استعلام پلاک فعال','price'=>32000,'fields'=>['national_code']],
  ['id'=>'comprehensive_vehicle','category'=>'خودرویی','title'=>'استعلام جامع وضعیت خودرو','price'=>85000,'fields'=>['plate_number','national_code']],
  ['id'=>'license_negative_score','category'=>'خودرویی','title'=>'استعلام نمره منفی گواهینامه','price'=>32000,'fields'=>['national_code','license_number']],
  ['id'=>'third_party_history','category'=>'خودرویی','title'=>'استعلام سوابق بیمه شخص ثالث','price'=>15000,'fields'=>['plate_number','national_code']],
  ['id'=>'periodic_service','category'=>'رایگان','title'=>'سرویس دوره‌ای خودرو','price'=>0,'fields'=>['vehicle_type','plate_number','current_km','next_km','replaced_parts']],
  ['id'=>'plate_appointment','category'=>'رایگان','title'=>'نوبت‌دهی تعویض پلاک','price'=>0,'fields'=>[],'url'=>'https://nobatdehi.epolice.ir/'],
  ['id'=>'daily_car_price','category'=>'رایگان','title'=>'قیمت روز خودرو','price'=>0,'fields'=>[],'url'=>'https://asbe-bokhar.com/'],
  ['id'=>'bank_card','category'=>'بانکی','title'=>'استعلام کارت بانکی','price'=>5000,'fields'=>['card_number']],
  ['id'=>'iban','category'=>'بانکی','title'=>'استعلام شماره شبا','price'=>5000,'fields'=>['iban']],
  ['id'=>'sayad_check','category'=>'بانکی','title'=>'استعلام چک صیادی','price'=>10000,'fields'=>['sayad_id']],
  ['id'=>'returned_check','category'=>'بانکی','title'=>'استعلام چک برگشتی','price'=>15000,'fields'=>['national_code']],
  ['id'=>'card_to_iban','category'=>'بانکی','title'=>'تبدیل کارت بانکی به شبا','price'=>5000,'fields'=>['card_number']],
  ['id'=>'card_to_account','category'=>'بانکی','title'=>'تبدیل کارت بانکی به حساب','price'=>5000,'fields'=>['card_number']],
  ['id'=>'civil_identity_v2','category'=>'هویتی','title'=>'استعلام هویت ثبت احوال نسخه ۲','price'=>20000,'fields'=>['national_code','birth_date']],
  ['id'=>'mobile_national_code','category'=>'هویتی','title'=>'استعلام شماره موبایل با کد ملی','price'=>8000,'fields'=>['national_code','mobile']],
 ];
}
function inquiry_price(PDO $db, array $service): int {
 // Periodic vehicle maintenance is a free checklist service; ignore any old admin price override.
 if (($service['id'] ?? '') === 'periodic_service') return 0;
 $key='inquiry_price_'.$service['id']; $q=$db->prepare('SELECT setting_value FROM settings WHERE setting_key=? LIMIT 1'); $q->execute([$key]);
 $v=$q->fetchColumn(); return $v===false?(int)$service['price']:max(0,(int)$v);
}
function inquiry_validate(string $id,array $input,array $fields): ?string {
 foreach($fields as $field) {
  $value = $input[$field] ?? null;
  if ($field === 'replaced_parts') {
   if (!is_array($value) || count($value) < 1) return 'حداقل یک مورد از قطعات تعویض‌شده را انتخاب کنید.';
   continue;
  }
  if (trim((string)$value) === '') return 'تکمیل همه فیلدهای ضروری الزامی است.';
 }
 if(isset($input['national_code']) && !preg_match('/^\d{10}$/',(string)$input['national_code'])) return 'کد ملی باید ۱۰ رقم باشد.';
 if(isset($input['mobile']) && !preg_match('/^09\d{9}$/',(string)$input['mobile'])) return 'شماره موبایل معتبر نیست.';
 if(isset($input['card_number']) && !preg_match('/^\d{16}$/',(string)$input['card_number'])) return 'شماره کارت باید ۱۶ رقم باشد.';
 if(isset($input['iban']) && !preg_match('/^(IR)?\d{24}$/i',(string)$input['iban'])) return 'شماره شبا معتبر نیست.';
 if(isset($input['sayad_id']) && !preg_match('/^\d{16}$/',(string)$input['sayad_id'])) return 'شناسه صیادی باید ۱۶ رقم باشد.';
 return null;
}
function handle_inquiries_api(PDO $db, string $action, int $userId, bool $isAdmin): void {
 if (!in_array($action,['pay_sale_contract','get_inquiry_catalog','run_inquiry','get_inquiry_archive','get_inquiry_details','delete_inquiry_archive','save_inquiry_prices','get_inquiry_prices'],true)) return;
 if ($userId<1) inquiry_json(['success'=>false,'message'=>'ابتدا وارد حساب شوید'],401);
 $services=inquiry_services();
 if($action==='pay_sale_contract'){
  $data=json_decode(file_get_contents('php://input'),true)?:[];$contractId=(int)($data['id']??$_POST['id']??0);
  if($contractId<1)inquiry_json(['success'=>false,'message'=>'شناسه قرارداد نامعتبر است'],422);
  $price=(int)getSetting('sale_contract_price','0');
  if($price<=0)inquiry_json(['success'=>false,'code'=>'PRICE_NOT_CONFIGURED','message'=>'هزینه مبایعه‌نامه هنوز در پنل مدیریت تنظیم نشده است'],422);
  try{
   $db->beginTransaction();
   $c=$db->prepare('SELECT id,payment_status FROM sale_contracts WHERE id=? AND user_id=? FOR UPDATE');$c->execute([$contractId,$userId]);$contract=$c->fetch(PDO::FETCH_ASSOC);
   if(!$contract)throw new RuntimeException('قرارداد پیدا نشد');
   if(($contract['payment_status']??'')==='paid'){$db->commit();inquiry_json(['success'=>true,'message'=>'این قرارداد قبلاً پرداخت شده است']);}
   $db->exec("CREATE TABLE IF NOT EXISTS wallets (user_id INT PRIMARY KEY,balance BIGINT NOT NULL DEFAULT 0,updated_at DATETIME DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP)");
   $db->prepare('INSERT IGNORE INTO wallets(user_id,balance) VALUES(?,0)')->execute([$userId]);
   $w=$db->prepare('SELECT balance FROM wallets WHERE user_id=? FOR UPDATE');$w->execute([$userId]);$balance=(int)$w->fetchColumn();
   if($balance<$price){$db->rollBack();inquiry_json(['success'=>false,'code'=>'INSUFFICIENT_BALANCE','required'=>$price,'balance'=>$balance,'shortage'=>$price-$balance,'message'=>'موجودی کیف پول کافی نیست'],402);}
   $db->prepare('UPDATE wallets SET balance=balance-? WHERE user_id=?')->execute([$price,$userId]);
   $db->prepare("INSERT INTO wallet_transactions(user_id,amount,type,status,description,created_at,processed_at) VALUES(?,?,'contract','approved','هزینه ثبت مبایعه‌نامه',NOW(),NOW())")->execute([$userId,-$price]);
   $tx=(int)$db->lastInsertId();
   $db->prepare("UPDATE sale_contracts SET payment_status='paid',payment_amount=?,paid_at=NOW(),wallet_transaction_id=? WHERE id=? AND user_id=?")->execute([$price,$tx,$contractId,$userId]);
   $db->commit();inquiry_json(['success'=>true,'message'=>'هزینه مبایعه‌نامه از کیف پول پرداخت شد','charged_amount'=>$price,'balance'=>$balance-$price]);
  }catch(Throwable $e){if($db->inTransaction())$db->rollBack();error_log('pay_sale_contract: '.$e->getMessage());inquiry_json(['success'=>false,'message'=>'پرداخت مبایعه‌نامه انجام نشد'],500);}
 }
 if($action==='get_inquiry_catalog'){
  $connection = novinone_connection_status();
  $out=[]; foreach($services as $s){$s['price']=inquiry_price($db,$s);$s['provider_available']=novinone_service_available($s['id']);$out[]=$s;}
  inquiry_json([
   'success'=>true,
   'provider_mode'=>$connection['mode'],
   'provider_message'=>$connection['message'],
   'services'=>$out
  ]);
 }
 if($action==='get_inquiry_prices'){
  if(!$isAdmin) inquiry_json(['success'=>false,'message'=>'دسترسی غیرمجاز'],403);
  $out=[];foreach($services as $s)$out[$s['id']]=inquiry_price($db,$s);
  $out['sale_contract_price']=(int)getSetting('sale_contract_price','0');
  inquiry_json(['success'=>true,'prices'=>$out]);
 }
 if($action==='save_inquiry_prices'){
  if(!$isAdmin) inquiry_json(['success'=>false,'message'=>'دسترسی غیرمجاز'],403);
  $data=json_decode(file_get_contents('php://input'),true)?:[];
  try{$db->beginTransaction();foreach($services as $s){$v=filter_var($data[$s['id']]??null,FILTER_VALIDATE_INT);if($v===false||$v<0||$v>100000000)throw new RuntimeException('یکی از قیمت‌ها معتبر نیست: '.$s['title']);$st=$db->prepare("INSERT INTO settings(setting_key,setting_value) VALUES(?,?) ON DUPLICATE KEY UPDATE setting_value=VALUES(setting_value)");$st->execute(['inquiry_price_'.$s['id'],(string)$v]);}
   $contract=filter_var($data['sale_contract_price']??null,FILTER_VALIDATE_INT);if($contract===false||$contract<0||$contract>100000000)throw new RuntimeException('قیمت مبایعه‌نامه معتبر نیست');
   $st=$db->prepare("INSERT INTO settings(setting_key,setting_value) VALUES('sale_contract_price',?) ON DUPLICATE KEY UPDATE setting_value=VALUES(setting_value)");$st->execute([(string)$contract]);$db->commit();inquiry_json(['success'=>true,'message'=>'قیمت‌ها ذخیره شدند']);
  }catch(Throwable $e){if($db->inTransaction())$db->rollBack();inquiry_json(['success'=>false,'message'=>$e->getMessage()],422);}
 }
 if($action==='get_inquiry_archive'){
  $cleanup=$db->prepare('DELETE FROM inquiry_archive WHERE user_id=? AND created_at < DATE_SUB(NOW(), INTERVAL 30 DAY)');
  $cleanup->execute([$userId]);
  $st=$db->prepare('SELECT id,service_id,service_title,amount,status,provider_reference,created_at FROM inquiry_archive WHERE user_id=? ORDER BY id DESC LIMIT 200');$st->execute([$userId]);inquiry_json(['success'=>true,'data'=>$st->fetchAll(PDO::FETCH_ASSOC)]);
 }
 if($action==='get_inquiry_details'||$action==='delete_inquiry_archive'){
  $id=(int)($_GET['id']??0);if($id<1)inquiry_json(['success'=>false,'message'=>'شناسه نامعتبر است'],422);
  if($action==='get_inquiry_details'){$st=$db->prepare('SELECT * FROM inquiry_archive WHERE id=? AND user_id=?');$st->execute([$id,$userId]);$row=$st->fetch(PDO::FETCH_ASSOC);if(!$row)inquiry_json(['success'=>false,'message'=>'رکورد پیدا نشد'],404);$row['result_data']=json_decode($row['result_data'],true);$row['input_data']=json_decode($row['input_data'],true);inquiry_json(['success'=>true,'data'=>$row]);}
  $st=$db->prepare('DELETE FROM inquiry_archive WHERE id=? AND user_id=?');$st->execute([$id,$userId]);inquiry_json(['success'=>$st->rowCount()>0]);
 }
 if($action==='run_inquiry'){
  if(($_SERVER['REQUEST_METHOD']??'GET')!=='POST')inquiry_json(['success'=>false,'message'=>'متد نامعتبر'],405);
  $data=json_decode(file_get_contents('php://input'),true)?:[];$serviceId=(string)($data['service_id']??'');$input=is_array($data['input']??null)?$data['input']:[];
  $service=null;foreach($services as $s)if($s['id']===$serviceId){$service=$s;break;}if(!$service)inquiry_json(['success'=>false,'message'=>'سرویس نامعتبر است'],404);
  if (!novinone_service_available($serviceId)) inquiry_json(['success'=>false,'code'=>'PROVIDER_NOT_CONFIGURED','message'=>'این استعلام هنوز به سرویس‌دهنده معتبر متصل نشده و امکان پرداخت آن وجود ندارد.'],503);
  $validation=inquiry_validate($serviceId,$input,$service['fields']);if($validation)inquiry_json(['success'=>false,'message'=>$validation],422);
  $price=inquiry_price($db,$service);
  $requestKey=trim((string)($data['request_key']??''));if($requestKey===''||strlen($requestKey)>80)inquiry_json(['success'=>false,'message'=>'شناسه یکتای درخواست نامعتبر است'],422);
  $existing=$db->prepare('SELECT id,status,result_data,amount FROM inquiry_archive WHERE user_id=? AND request_key=? LIMIT 1');$existing->execute([$userId,$requestKey]);$prev=$existing->fetch(PDO::FETCH_ASSOC);
  if($prev){$prev['result_data']=json_decode($prev['result_data'],true);inquiry_json(['success'=>true,'duplicate'=>true,'data'=>$prev]);}
  $db->exec("CREATE TABLE IF NOT EXISTS wallets (user_id INT PRIMARY KEY,balance BIGINT NOT NULL DEFAULT 0,updated_at DATETIME DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP)");
  $db->beginTransaction();
  try{
   $db->prepare('INSERT IGNORE INTO wallets(user_id,balance) VALUES(?,0)')->execute([$userId]);
   $w=$db->prepare('SELECT balance FROM wallets WHERE user_id=? FOR UPDATE');$w->execute([$userId]);$balance=(int)$w->fetchColumn();
   if($balance<$price)throw new RuntimeException('موجودی کیف پول کافی نیست. لطفاً کیف پول را شارژ کنید.');
   $db->prepare('UPDATE wallets SET balance=balance-? WHERE user_id=?')->execute([$price,$userId]);
   $tx=$db->prepare("INSERT INTO wallet_transactions(user_id,amount,type,status,description,created_at,processed_at) VALUES(?,?,'inquiry','approved',?,NOW(),NOW())");
   $tx->execute([$userId,-$price,'هزینه '.$service['title']]);$txId=(int)$db->lastInsertId();
   $ins=$db->prepare("INSERT INTO inquiry_archive(user_id,service_id,service_title,amount,status,request_key,input_data,result_data,wallet_transaction_id,created_at) VALUES(?,?,?,?, 'processing', ?, ?, NULL, ?, NOW())");
   $ins->execute([$userId,$serviceId,$service['title'],$price,$requestKey,json_encode($input,JSON_UNESCAPED_UNICODE),$txId]);$archiveId=(int)$db->lastInsertId();
   $db->commit();
  }catch(Throwable $e){if($db->inTransaction())$db->rollBack();inquiry_json(['success'=>false,'message'=>$e->getMessage()],422);}
  // Provider call occurs only after atomic wallet debit. Live NovinOne adapter handles documented services.
  $provider=novinone_call($serviceId,$input);
  $db->beginTransaction();
  try{
   if($provider['ok']){
    $status=(empty($provider['data']['response']))?'empty':'success';
    $db->prepare('UPDATE inquiry_archive SET status=?,provider_reference=?,result_data=?,completed_at=NOW() WHERE id=? AND user_id=?')->execute([$status,$provider['data']['reference_id']??null,json_encode($provider['data']??[],JSON_UNESCAPED_UNICODE),$archiveId,$userId]);
    $db->commit();
    inquiry_json(['success'=>true,'message'=>$provider['message']??'استعلام انجام شد','balance'=>$balance-$price,'charged_amount'=>$price,'archive_id'=>$archiveId,'result'=>$provider['data']??[],'status'=>$status,'provider'=>'NovinOne']);
   }
   // Refund on definite failure/timeout. The archive is retained as a failed audit record.
   $db->prepare('UPDATE wallets SET balance=balance+? WHERE user_id=?')->execute([$price,$userId]);
   $db->prepare("INSERT INTO wallet_transactions(user_id,amount,type,status,description,created_at,processed_at) VALUES(?,?,'refund','approved',?,NOW(),NOW())")->execute([$userId,$price,'بازگشت وجه استعلام ناموفق '.$service['title']]);
   $db->prepare('UPDATE inquiry_archive SET status=?,provider_reference=?,result_data=?,completed_at=NOW(),refunded=1 WHERE id=? AND user_id=?')->execute(['failed',$provider['provider_code']??null,json_encode($provider,JSON_UNESCAPED_UNICODE),$archiveId,$userId]);
   $db->commit();inquiry_json(['success'=>false,'message'=>$provider['message']??'استعلام ناموفق بود؛ مبلغ بازگشت داده شد.','refunded'=>true,'archive_id'=>$archiveId,'provider'=>'NovinOne'],502);
  }catch(Throwable $e){if($db->inTransaction())$db->rollBack();inquiry_json(['success'=>false,'message'=>'خطا در ثبت نتیجه؛ با پشتیبانی تماس بگیرید','archive_id'=>$archiveId],500);}
 }
}
