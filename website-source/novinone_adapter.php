<?php
/**
 * NovinOne LIVE adapter.
 * Put API credentials here on the server only. Never commit real values to a public repo.
 */
declare(strict_types=1);
function novinone_config(): array {
    static $config = null;
    if ($config !== null) return $config;
    $localPath = __DIR__ . '/novinone.local.php';
    $local = is_file($localPath) ? require $localPath : [];
    if (!is_array($local)) $local = [];
    $config = [
        'api_base' => rtrim((string)(getenv('NOVINONE_API_BASE') ?: ($local['api_base'] ?? 'https://api.novin.one/v1')), '/'),
        'api_key' => (string)(getenv('NOVINONE_API_KEY') ?: ($local['api_key'] ?? '')),
        'api_password' => (string)(getenv('NOVINONE_API_PASSWORD') ?: ($local['api_password'] ?? '')),
    ];
    return $config;
}
function novinone_is_configured(): bool {
    $config = novinone_config();
    return $config['api_key'] !== '' && $config['api_password'] !== '';
}
function novinone_connection_status(): array {
    static $status = null;
    if ($status !== null) return $status;
    if (!novinone_is_configured()) {
        $status = [
            'ok' => false,
            'mode' => 'unconfigured',
            'message' => 'کلیدهای اتصال نوین‌وان روی سرور تنظیم نشده‌اند.',
        ];
        return $status;
    }
    $token = novinone_token();
    if (empty($token['ok'])) {
        $status = [
            'ok' => false,
            'mode' => 'offline',
            'message' => (string)($token['message'] ?? 'اتصال به نوین‌وان برقرار نشد.'),
        ];
        return $status;
    }
    $status = [
        'ok' => true,
        'mode' => 'live',
        'message' => 'احراز هویت نوین‌وان با موفقیت انجام شد.',
    ];
    return $status;
}

function novinone_service_available(string $serviceId): bool {
    $localServices = ['periodic_service', 'plate_appointment', 'daily_car_price'];
    $remoteServices = ['bank_card', 'iban', 'sayad_check', 'returned_check', 'card_to_iban', 'card_to_account', 'civil_identity_v2', 'mobile_national_code'];
    if (in_array($serviceId, $localServices, true)) return true;
    if (!in_array($serviceId, $remoteServices, true)) return false;
    $connection = novinone_connection_status();
    return !empty($connection['ok']);
}

function novinone_http(string $method, string $url, array $headers = [], ?array $body = null): array {
    if (!function_exists('curl_init')) return ['ok'=>false,'retryable'=>false,'provider_code'=>'CURL_MISSING','message'=>'افزونه cURL روی سرور فعال نیست'];
    $ch=curl_init($url);
    $opts=[CURLOPT_RETURNTRANSFER=>true,CURLOPT_CUSTOMREQUEST=>strtoupper($method),CURLOPT_HTTPHEADER=>$headers,CURLOPT_CONNECTTIMEOUT=>12,CURLOPT_TIMEOUT=>35,CURLOPT_SSL_VERIFYPEER=>true,CURLOPT_SSL_VERIFYHOST=>2];
    if($body!==null)$opts[CURLOPT_POSTFIELDS]=json_encode($body,JSON_UNESCAPED_UNICODE|JSON_UNESCAPED_SLASHES);
    curl_setopt_array($ch,$opts);$raw=curl_exec($ch);$errno=curl_errno($ch);$error=curl_error($ch);$status=(int)curl_getinfo($ch,CURLINFO_HTTP_CODE);curl_close($ch);
    if($raw===false)return ['ok'=>false,'retryable'=>true,'provider_code'=>'NETWORK_'.$errno,'message'=>'ارتباط با نوین‌وان برقرار نشد: '.$error];
    $json=json_decode($raw,true);
    if(!is_array($json))return ['ok'=>false,'retryable'=>$status>=500,'provider_code'=>'INVALID_JSON','message'=>'پاسخ سرویس‌دهنده قابل پردازش نیست','http_status'=>$status,'raw'=>substr((string)$raw,0,1200)];
    if($status<200||$status>=300||(array_key_exists('success',$json)&&$json['success']===false)){
        return ['ok'=>false,'retryable'=>($status>=500||$status===429),'provider_code'=>(string)($json['code']??('HTTP_'.$status)),'message'=>(string)($json['message']??'سرویس‌دهنده درخواست را نپذیرفت'),'http_status'=>$status,'provider_response'=>$json];
    }
    return ['ok'=>true,'data'=>$json,'provider_code'=>'NOVINONE_OK','message'=>(string)($json['message']??'استعلام با موفقیت انجام شد'),'http_status'=>$status];
}
function novinone_token(bool $force=false): array {
    $config = novinone_config();
    if (!novinone_is_configured()) return ['ok'=>false,'message'=>'اطلاعات اتصال نوین‌وان در فایل novinone.local.php یا متغیرهای محیطی سرور تنظیم نشده است'];
    $file=rtrim(sys_get_temp_dir(),DIRECTORY_SEPARATOR).DIRECTORY_SEPARATOR.'esalat_novinone_'.substr(hash('sha256',__DIR__),0,16).'.json';
    $cache=[];
    if(!$force&&is_file($file)){
        $cache=json_decode((string)@file_get_contents($file),true)?:[];
        if(!empty($cache['accessToken'])&&(int)($cache['expiresAt']??0)>time()+120)return ['ok'=>true,'token'=>$cache['accessToken']];
        if(!empty($cache['refreshToken'])&&(int)($cache['refreshExpiresAt']??0)>time()+120){
            $rr=novinone_http('POST',$config['api_base'].'/token/refresh',['Content-Type: application/json'],['accessToken'=>$cache['accessToken']??'','refreshToken'=>$cache['refreshToken']]);
            $d=$rr['data']??[];$d=$d['data']??$d;
            if($rr['ok']&&!empty($d['accessToken'])){
                $save=['accessToken'=>$d['accessToken'],'refreshToken'=>$d['refreshToken']??$cache['refreshToken'],'expiresAt'=>time()+47*3600,'refreshExpiresAt'=>time()+6*86400];
                @file_put_contents($file,json_encode($save),LOCK_EX);@chmod($file,0600);return ['ok'=>true,'token'=>$save['accessToken']];
            }
        }
    }
    $login=novinone_http('POST',$config['api_base'].'/token/get',['Content-Type: application/json'],['apiKey'=>$config['api_key'],'apiPassword'=>$config['api_password']]);
    $d=$login['data']??[];$d=$d['data']??$d;
    if(!$login['ok']||empty($d['accessToken']))return ['ok'=>false,'message'=>$login['message']??'دریافت توکن نوین‌وان ناموفق بود','provider_code'=>$login['provider_code']??'TOKEN_FAILED'];
    $save=['accessToken'=>$d['accessToken'],'refreshToken'=>$d['refreshToken']??'','expiresAt'=>time()+47*3600,'refreshExpiresAt'=>time()+6*86400];
    @file_put_contents($file,json_encode($save),LOCK_EX);@chmod($file,0600);return ['ok'=>true,'token'=>$save['accessToken']];
}
function novinone_call(string $serviceId,array $input): array {
    $config = novinone_config();
    if ($serviceId === 'periodic_service') {
        $parts = array_values(array_filter((array)($input['replaced_parts'] ?? []), 'is_string'));
        return ['ok'=>true,'message'=>'اطلاعات سرویس دوره‌ای ثبت شد','data'=>['provider'=>'local','service'=>'periodic_service','vehicle_type'=>$input['vehicle_type']??'','plate_number'=>$input['plate_number']??'','current_km'=>(int)($input['current_km']??0),'next_km'=>(int)($input['next_km']??0),'replaced_parts'=>$parts,'saved_at'=>date('c')]];
    }
    if ($serviceId === 'plate_appointment') return ['ok'=>true,'message'=>'برای دریافت نوبت به سامانه رسمی مراجعه کنید','data'=>['provider'=>'external_link','url'=>'https://nobatdehi.epolice.ir/']];
    if ($serviceId === 'daily_car_price') return ['ok'=>true,'message'=>'برای مشاهده قیمت روز خودرو به منبع قیمت مراجعه کنید','data'=>['provider'=>'external_link','url'=>'https://asbe-bokhar.com/']];
    $routes=[
      'bank_card'=>['/cards',['number'=>'card_number']],
      'iban'=>['/ibans',['value'=>'iban']],
      'sayad_check'=>['/chequeV2',['sayadId'=>'sayad_id']],
      'returned_check'=>['/returnedCheck',['nationalCode'=>'national_code']],
      'card_to_iban'=>['/cardsIban',['number'=>'card_number']],
      'card_to_account'=>['/cardsDeposit',['number'=>'card_number']],
      'civil_identity_v2'=>['/identity_v2',['nationalCode'=>'national_code','birthDate'=>'birth_date']],
      'mobile_national_code'=>['/verifyMobile',['mobile'=>'mobile','nationalCode'=>'national_code']]
    ];
    if(!isset($routes[$serviceId]))return ['ok'=>false,'retryable'=>false,'provider_code'=>'ENDPOINT_NOT_DOCUMENTED','message'=>'Endpoint رسمی این سرویس در مستندات ارسالی وجود ندارد؛ پاسخ ساختگی تولید نشد.'];
    [$path,$map]=$routes[$serviceId];$query=[];
    foreach($map as $remote=>$local){if(!isset($input[$local])||trim((string)$input[$local])==='')return ['ok'=>false,'retryable'=>false,'provider_code'=>'MISSING_PARAMETER','message'=>'پارامتر الزامی ارسال نشده است: '.$local];$query[$remote]=trim((string)$input[$local]);}
    $token=novinone_token();if(!$token['ok'])return ['ok'=>false,'retryable'=>true,'provider_code'=>'TOKEN_FAILED','message'=>$token['message']];
    $url=$config['api_base'].$path.'?'.http_build_query($query);
    $result=novinone_http('GET',$url,['Accept: application/json','Authorization: Bearer '.$token['token']]);
    if(!$result['ok']&&(int)($result['http_status']??0)===401){$token=novinone_token(true);if($token['ok'])$result=novinone_http('GET',$url,['Accept: application/json','Authorization: Bearer '.$token['token']]);}
    if(!$result['ok'])return $result;
    $result['data']=['reference_id'=>$result['data']['reference']??($result['data']['trackId']??null),'provider'=>'NovinOne','response'=>$result['data']];
    return $result;
}
