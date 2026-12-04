<?php
/**
 * NovinOne adapter - MOCK ONLY.
 * Replace this file's request/response implementation when official credentials
 * and NovinOne documentation are provided. Do not put credentials in the app.
 */
declare(strict_types=1);

function novinone_mock_call(string $serviceId, array $payload, string $scenario = 'success'): array {
    $fixtures = [
      'vehicle_fines'=>['total_amount'=>2450000,'items'=>[['title'=>'توقف در محل ممنوع','amount'=>630000,'city'=>'تهران','date'=>'1405/08/12'],['title'=>'سرعت غیرمجاز','amount'=>1820000,'city'=>'کرج','date'=>'1405/08/18']]],
      'active_plate'=>['active_plates'=>[['plate'=>'ایران ۱۱ - ۱۲۳ الف ۴۵','vehicle'=>'پژو ۲۰۷','status'=>'فعال'],['plate'=>'ایران ۲۲ - ۴۵۶ ب ۷۸','vehicle'=>'دنا پلاس','status'=>'فعال']]],
      'comprehensive_vehicle'=>['vehicle'=>['brand'=>'ایران خودرو','model'=>'پژو ۲۰۷','year'=>1402,'color'=>'سفید','status'=>'فعال','insurance_valid'=>true,'technical_inspection_valid'=>true]],
      'license_negative_score'=>['negative_score'=>5,'license_status'=>'معتبر'],
      'third_party_history'=>['insurance'=>['company'=>'بیمه نمونه','policy_status'=>'فعال','start_date'=>'1405/01/01','end_date'=>'1406/01/01','claims_count'=>1]],
      'periodic_service'=>['items'=>[['title'=>'تعویض روغن موتور','interval_km'=>10000,'due_km'=>50000,'status'=>'نزدیک به موعد'],['title'=>'فیلتر هوا','interval_km'=>10000,'due_km'=>50000,'status'=>'نزدیک به موعد'],['title'=>'بازدید لنت ترمز','interval_km'=>20000,'due_km'=>60000,'status'=>'در موعد بعدی']]],
      'bank_card'=>['bank_name'=>'بانک نمونه','card_status'=>'معتبر','masked_card'=>'6037-99**-****-7890'],
      'iban'=>['bank_name'=>'بانک نمونه','account_status'=>'فعال','iban'=>'IR120170000000123456789012'],
      'sayad_check'=>['check_status'=>'ثبت‌شده','owner_match'=>true,'transfer_status'=>'بدون انتقال ثبت‌شده'],
      'returned_check'=>['returned_check_count'=>0,'case_status'=>'موردی در داده آزمایشی یافت نشد'],
      'card_to_iban'=>['iban'=>'IR120170000000123456789012','bank_name'=>'بانک نمونه'],
      'card_to_account'=>['account_number'=>'012345678901','bank_name'=>'بانک نمونه'],
      'civil_identity_v2'=>['identity'=>['first_name'=>'کاربر','last_name'=>'آزمایشی','status'=>'تطبیق آزمایشی موفق']],
      'mobile_national_code'=>['mobile'=>'0912****000','ownership_match'=>true],
    ];
    if ($scenario === 'timeout') {
      usleep(250000);
      return ['ok'=>false,'retryable'=>true,'provider_code'=>'MOCK_TIMEOUT','message'=>'پایان مهلت پاسخ آزمایشی'];
    }
    if ($scenario === 'provider_error') return ['ok'=>false,'retryable'=>false,'provider_code'=>'MOCK_PROVIDER_ERROR','message'=>'خطای ساختگی سرویس‌دهنده'];
    if ($scenario === 'provider_empty') return ['ok'=>true,'data'=>[],'provider_code'=>'MOCK_EMPTY','message'=>'در داده‌های آزمایشی نتیجه‌ای یافت نشد'];
    if (!isset($fixtures[$serviceId])) return ['ok'=>false,'retryable'=>false,'provider_code'=>'MOCK_UNSUPPORTED','message'=>'سرویس آزمایشی تعریف نشده است'];
    return ['ok'=>true,'data'=>array_merge(['reference_id'=>'MOCK-'.strtoupper(substr(sha1($serviceId.microtime(true)),0,10))],$fixtures[$serviceId]),'provider_code'=>'MOCK_SUCCESS','message'=>'پاسخ ساختگی موفق'];
}
