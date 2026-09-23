<?php
// ==========================================
// غیرفعال کردن کامل خطاها برای جلوگیری از کرش فلاتر
// ==========================================
ini_set('display_errors', 0);
ini_set('display_startup_errors', 0);
error_reporting(0);

require_once 'config.php'; 

header('Content-Type: application/json; charset=utf-8');
header('Access-Control-Allow-Origin: *');
header('Access-Control-Allow-Methods: POST, GET, OPTIONS');
header('Access-Control-Allow-Headers: Content-Type');

if ($_SERVER['REQUEST_METHOD'] == 'OPTIONS') {
    http_response_code(200);
    exit();
}

try {
    $db = getDB();
} catch (Exception $e) {
    die(json_encode(['status' => 'error', 'message' => 'خطا در اتصال به دیتابیس']));
}

// ==========================================
// مدیریت سشن
// ==========================================
if (session_status() == PHP_SESSION_NONE) {
    if (isset($_COOKIE['PHPSESSID']) && !empty($_COOKIE['PHPSESSID'])) {
        session_id($_COOKIE['PHPSESSID']);
    }
    session_start();
}

if (!isset($_SESSION['user_id']) || empty($_SESSION['user_id'])) {
    echo json_encode(['status' => 'error', 'message' => 'لطفاً ابتدا وارد شوید']);
    exit;
}

 $userId = $_SESSION['user_id'];
 $mobile = $_SESSION['username'] ?? '';
 $action = isset($_GET['action']) ? $_GET['action'] : '';

// ==========================================
// اکشن: بررسی وضعیت خرید برنامه
// ==========================================
if ($action == 'check_app_purchase') {
    $stmt = $db->prepare("SELECT app_purchased, app_purchase_date FROM users WHERE id = :id");
    $stmt->execute([':id' => $userId]);
    $user = $stmt->fetch();
    
    echo json_encode([
        'status' => 'success',
        'app_purchased' => $user ? intval($user['app_purchased']) : 0,
        'app_purchase_date' => $user ? $user['app_purchase_date'] : null
    ]);
    exit;
}

// ==========================================
// اکشن: ارسال رسید برای خرید برنامه (سازگار با دیتابیس فعلی شما)
// ==========================================
if ($action == 'submit_app_receipt') {
    
    // بررسی وجود فایل
    if (!isset($_FILES['receipt']) || $_FILES['receipt']['error'] !== UPLOAD_ERR_OK) {
        echo json_encode(['status' => 'error', 'message' => 'لطفاً تصویر رسید را انتخاب کنید']);
        exit;
    }
    
    // بررسی حجم فایل (حداکثر 5 مگابایت)
    if ($_FILES['receipt']['size'] > 5 * 1024 * 1024) {
        echo json_encode(['status' => 'error', 'message' => 'حجم فایل نباید بیشتر از 5 مگابایت باشد']);
        exit;
    }
    
    // بررسی اینکه کاربر قبلاً برنامه رو خریده یا نه
    $stmt = $db->prepare("SELECT app_purchased FROM users WHERE id = :id");
    $stmt->execute([':id' => $userId]);
    $user = $stmt->fetch();
    
    if ($user && intval($user['app_purchased']) == 1) {
        echo json_encode(['status' => 'error', 'message' => 'شما قبلاً برنامه را خریداری کرده‌اید']);
        exit;
    }
    
    // ✅ دریافت قیمت برنامه
    $months = intval($_POST['months'] ?? 1);
    if (!in_array($months, [1, 3], true)) $months = 1;
    $appPrice = intval(getSetting('app_purchase_price', '499000'));
    $monthlyPrice = intval(getSetting('monthly_subscription_price', '399000'));
    $totalAmount = $appPrice + ($monthlyPrice * $months);
    
    // ✅ تبدیل تصویر به Base64 (طبق ساختار دیتابیس شما)
    $imageData = file_get_contents($_FILES['receipt']['tmp_name']);
    $base64Image = 'data:' . $_FILES['receipt']['type'] . ';base64,' . base64_encode($imageData);
    
    // ✅ ذخیره در دیتابیس با ستون‌های دقیق جدول receipts
    try {
        $stmt = $db->prepare("INSERT INTO receipts (
            amount, 
            receipt, 
            date, 
            user_mobile, 
            user_name, 
            is_viewed, 
            status, 
            type, 
            purchase_type, 
            created_at, 
            updated_at
        ) VALUES (
            :amount, 
            :receipt, 
            NOW(), 
            :user_mobile, 
            :user_name, 
            0, 
            'pending', 
            'subscription_and_app', 
            'app_purchase', 
            NOW(), 
            NOW()
        )");
        
        $stmt->execute([
            ':amount' => strval($totalAmount),
            ':receipt' => $base64Image,
            ':user_mobile' => $mobile,
            ':user_name' => $mobile
        ]);
        
    } catch (Exception $e) {
        echo json_encode(['status' => 'error', 'message' => 'خطا در ثبت در دیتابیس']);
        exit;
    }
    
    // ارسال پیام به ادمین
    try {
        $messageText = "📱 درخواست خرید برنامه\n";
        $messageText .= "👤 کاربر: $mobile (شناسه: $userId)\n";
        $messageText .= "💰 مبلغ: " . number_format($totalAmount) . " تومان\n";
        $messageText .= "📌 نوع: خرید برنامه + اشتراک";
        
        $stmt = $db->prepare("INSERT INTO messages (from_user_mobile, from_user_name, text, date, type, is_read) 
                              VALUES (:mobile, :name, :text, NOW(), 'app_purchase', 0)");
        $stmt->execute([
            ':mobile' => $mobile,
            ':name' => $mobile,
            ':text' => $messageText
        ]);
    } catch (Exception $e) {}
    
    echo json_encode([
        'status' => 'success',
        'message' => 'رسید با موفقیت ارسال شد. پس از تایید ادمین، برنامه شما فعال می‌شود.'
    ]);
    exit;
}

echo json_encode(['status' => 'error', 'message' => 'Action not defined']);
exit;
?>
