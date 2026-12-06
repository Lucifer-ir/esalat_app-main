<?php
ini_set('display_errors', 0);
error_reporting(0);
require_once 'config.php';
header('Content-Type: application/json');

// 1. اول دیتابیس وصل بشه
$db = getDB();

// 2. توابع کمکی تعریف بشن
if (!function_exists('isLoggedIn')) {
    function isLoggedIn() {
        return isset($_SESSION['user_id']) && !empty($_SESSION['user_id']);
    }
}
if (!function_exists('isAdmin')) {
    function isAdmin() {
        return isset($_SESSION['role']) && $_SESSION['role'] === 'admin';
    }
}
if (!function_exists('getSetting')) {
    function getSetting($key, $default = '') {
        global $db;
        try {
            $stmt = $db->prepare("SELECT setting_value FROM settings WHERE setting_key = :key");
            $stmt->execute([':key' => $key]);
            $row = $stmt->fetch();
            return $row ? $row['setting_value'] : $default;
        } catch (Exception $e) { return $default; }
    }
}
if (!function_exists('updateSetting')) {
    function updateSetting($key, $value) {
        global $db;
        try {
            // Update every legacy duplicate too; older settings tables may not
            // have a UNIQUE index on setting_key.
            $stmt = $db->prepare("UPDATE settings SET setting_value = :value WHERE setting_key = :key");
            $stmt->execute([':key' => $key, ':value' => $value]);
            if ($stmt->rowCount() === 0) {
                $check = $db->prepare("SELECT 1 FROM settings WHERE setting_key = :key LIMIT 1");
                $check->execute([':key' => $key]);
                if (!$check->fetchColumn()) {
                    $insert = $db->prepare("INSERT INTO settings (setting_key, setting_value) VALUES (:key, :value)");
                    $insert->execute([':key' => $key, ':value' => $value]);
                }
            }
        } catch (Throwable $e) {
            error_log('updateSetting failed for ' . (string)$key . ': ' . $e->getMessage());
        }
    }
}

// 3. متغیرهای اصلی ست بشن
$isAdmin = isAdmin();
$currentUser = $_SESSION['username'] ?? null;
$userId = $_SESSION['user_id'] ?? null;
$isSuperAdmin = ($currentUser === 'admin');

// 4. کنترل دسترسی‌ها - اصلاح شده
$publicActions = ['login', 'getSettings', 'getAllVehiclesForSearch', 'getAllVehiclesFull'];
$mobilePassThroughActions = [
    'approve_receipt',
    'getUserInfo', 
    'getGroupCars', 
    'save_accident', 
    'save_expertise', 
    'save_damage', 
    'getArchiveList',
    'getGroups',
    'get_all_user_reports',
    'get_accidents',
    'get_accident_details',
    'delete_accident',
    'get_damages',
    'get_damage_details',
    'delete_damage',
    'delete_price_drop',
    'get_sale_contracts', 'save_sale_contract', 'delete_sale_contract',
    'save_color_inspection', 'delete_color_inspection',
    'get_sale_contract_details', 'get_color_inspection_details',
    'get_expertises',
    'get_expertise_details',
    'delete_expertise',
    'getSettings',
    'getAllVehiclesForSearch',
    'getAllVehiclesFull',
    'getVehicle',
    'saveVehicle',
    'deleteVehicle',
    'getGallery',
    'uploadImage',
    'deleteImage',
    'save_unverified_car',
    'getUnverifiedCars',
    'deleteUnverifiedCar',
    'verifyUnverifiedCar',
    'delete_knowledge',
    'approve_receipt',
    'extendSubscription',
    'get_wallet',
    'submit_wallet_charge',
    'delete_wallet_transaction',
    'pay_sale_contract', 'calculate_ejrat', 'get_inquiry_catalog', 'run_inquiry', 'get_inquiry_archive', 'get_inquiry_details', 'delete_inquiry_archive', 'get_inquiry_prices', 'save_inquiry_prices'
    , 'save_administrative_letter', 'update_administrative_letter', 'get_administrative_letters', 'delete_administrative_letter'
];

$currentAction = $_REQUEST['action'] ?? '';

if (in_array($currentAction, $publicActions)) {
    // دسترسی آزاد
} 
else if (in_array($currentAction, $mobilePassThroughActions)) {
    if (!isLoggedIn()) {
        $sessionId = $_COOKIE['PHPSESSID'] ?? '';
        if (!empty($sessionId)) {
            session_id($sessionId);
            session_start();
            $userId = $_SESSION['user_id'] ?? null;
            $currentUser = $_SESSION['username'] ?? null;
            $isAdmin = isAdmin();
            
            if (!isLoggedIn()) {
                echo json_encode(['success' => false, 'message' => 'لطفاً ابتدا وارد شوید']);
                exit;
            }
        } else {
            echo json_encode(['success' => false, 'message' => 'لطفاً ابتدا وارد شوید']);
            exit;
        }
    }
} 
else {
    if (!isLoggedIn()) {
        echo json_encode(['success' => false, 'message' => 'لطفاً ابتدا وارد شوید']);
        exit;
    }
}

$userId = $_SESSION['user_id'] ?? null;
$currentUser = $_SESSION['username'] ?? null;
$isAdmin = isAdmin();

// پاک‌سازی سراسری آرشیوها به‌صورت خودکار، حداکثر یک‌بار در هر ۲۴ ساعت.
// این بخش به باز کردن صفحه بایگانی توسط تک‌تک کاربران وابسته نیست.
if ($userId) {
    try {
        $lastCleanup = (string)getSetting('archive_cleanup_last_run', '');
        if ($lastCleanup === '' || strtotime($lastCleanup) === false || strtotime($lastCleanup) <= time() - 86400) {
            $archiveTablesForCleanup = [
                'damage_reports',
                'price_drop_reports',
                'expertise_reports',
                'sale_contracts',
                'color_inspection_reports',
                'accident_reports',
                'inquiry_archive',
                'administrative_letters'
            ];
            foreach ($archiveTablesForCleanup as $archiveTable) {
                try {
                    $db->exec("DELETE FROM {$archiveTable} WHERE created_at < DATE_SUB(NOW(), INTERVAL 30 DAY)");
                } catch (Throwable $cleanupError) {
                    error_log('Daily archive cleanup failed for ' . $archiveTable . ': ' . $cleanupError->getMessage());
                }
            }
            $saveCleanupTime = $db->prepare(
                "INSERT INTO settings (setting_key, setting_value) VALUES ('archive_cleanup_last_run', :ran_at)
                 ON DUPLICATE KEY UPDATE setting_value = VALUES(setting_value)"
            );
            $saveCleanupTime->execute([':ran_at' => date('Y-m-d H:i:s')]);
        }
    } catch (Throwable $cleanupStateError) {
        error_log('Archive cleanup scheduler failed: ' . $cleanupStateError->getMessage());
    }
}

$action = $_REQUEST['action'] ?? '';

// Official inquiries: separate service module, uses the authenticated session and shared PDO.
require_once __DIR__ . '/inquiries_api.php';
handle_inquiries_api($db, (string)$action, (int)$userId, (bool)$isAdmin);

if ($action === 'calculate_ejrat') {
    if (($_SERVER['REQUEST_METHOD'] ?? 'GET') !== 'POST') {
        echo json_encode(['success' => false, 'message' => 'متد درخواست نامعتبر است']);
        http_response_code(405);
        exit;
    }

    $payload = json_decode(file_get_contents('php://input'), true);
    if (!is_array($payload)) {
        echo json_encode(['success' => false, 'message' => 'اطلاعات محاسبه نامعتبر است']);
        http_response_code(422);
        exit;
    }

    $vehicleValue = filter_var($payload['vehicle_value'] ?? null, FILTER_VALIDATE_INT);
    $stoppedDays = filter_var($payload['stopped_days'] ?? null, FILTER_VALIDATE_INT);
    $ratePercent = filter_var($payload['rate_percent'] ?? null, FILTER_VALIDATE_FLOAT);
    $category = trim((string)($payload['vehicle_category'] ?? ''));
    $validCategories = ['passenger', 'taxi', 'heavy'];
    $validRates = [0.03, 0.05, 0.07];
    $validRate = false;
    if ($ratePercent !== false) {
        foreach ($validRates as $allowedRate) {
            if (abs((float)$ratePercent - $allowedRate) < 0.000001) {
                $validRate = true;
                break;
            }
        }
    }

    if ($vehicleValue === false || $vehicleValue <= 0 ||
        $stoppedDays === false || $stoppedDays <= 0 ||
        !in_array($category, $validCategories, true) || !$validRate) {
        echo json_encode(['success' => false, 'message' => 'اطلاعات محاسبه نامعتبر است']);
        http_response_code(422);
        exit;
    }

    // The app sends the selected daily percentage as 0.03, 0.05 or 0.07.
    // Formula shown in the calculator: current vehicle value × daily rate × days.
    $totalAmount = (int)round($vehicleValue * ((float)$ratePercent / 100) * $stoppedDays);
    echo json_encode([
        'success' => true,
        'total_amount' => $totalAmount,
        'vehicle_value' => (int)$vehicleValue,
        'vehicle_category' => $category,
        'stopped_days' => (int)$stoppedDays,
        'rate_percent' => (float)$ratePercent
    ], JSON_UNESCAPED_UNICODE);
    exit;
}

if ($action === 'login') {
    $username = $_POST['username'] ?? '';
    $password = $_POST['password'] ?? '';
    
    $stmt = $db->prepare("SELECT id, username, password_hash, role, is_active, subscription_expiry_date, auth_type FROM users WHERE username = :username");
    $stmt->execute([':username' => $username]);
    $user = $stmt->fetch();
    
    if ($user && password_verify($password, $user['password_hash'])) {
        if ($user['is_active'] == 1) {
            if ($user['role'] === 'admin') {
                $_SESSION['user_id'] = $user['id'];
                $_SESSION['username'] = $user['username'];
                $_SESSION['role'] = $user['role'];
                
                $sessionId = session_id();
                setcookie("PHPSESSID", $sessionId, time() + (86400 * 30), "/", "", false, true);
                header("Set-Cookie: PHPSESSID=" . $sessionId . "; path=/; Max-Age=2592000; SameSite=Lax; HttpOnly");
                
                echo json_encode(['success' => true, 'role' => 'admin']);
            } else {
                $remainingDays = 0;
                if ($user['subscription_expiry_date']) {
                    $now = new DateTime();
                    $now->setTime(0, 0, 0);
                    $expiry = new DateTime($user['subscription_expiry_date']);
                    $expiry->setTime(0, 0, 0);
                    $remainingDays = $now <= $expiry ? $now->diff($expiry)->days : 0;
                }
                
                $isMobileUser = (isset($user['auth_type']) && $user['auth_type'] === 'mobile');
                
                if ($remainingDays > 0 || $isMobileUser) {
                    $_SESSION['user_id'] = $user['id'];
                    $_SESSION['username'] = $user['username'];
                    $_SESSION['role'] = 'user';
                    
                    if ($isMobileUser) {
                        $sessionId = session_id();
                        setcookie("PHPSESSID", "", time() - 3600, "/");
                        setcookie("PHPSESSID", $sessionId, time() + (86400 * 365), "/", "", false, true);
                        header("Set-Cookie: PHPSESSID=" . $sessionId . "; path=/; Max-Age=31536000; SameSite=Lax; HttpOnly");
                    } else {
                        $sessionId = session_id();
                        setcookie("PHPSESSID", $sessionId, time() + (86400 * 30), "/", "", false, true);
                        header("Set-Cookie: PHPSESSID=" . $sessionId . "; path=/; Max-Age=2592000; SameSite=Lax; HttpOnly");
                    }
                    
                    echo json_encode(['success' => true, 'role' => 'user']);
                } else {
                    echo json_encode(['success' => false, 'message' => 'اشتراک شما به پایان رسیده است']);
                }
            }
        } else {
            echo json_encode(['success' => false, 'message' => 'حساب کاربری غیرفعال است']);
        }
    } else {
        echo json_encode(['success' => false, 'message' => 'نام کاربری یا رمز عبور اشتباه است']);
    }
    exit;
}

if ($action === 'getGroups') {
    $fixedGroups = [
        'ایران خودرو' => 'car',
        'سایپا' => 'caravan',
        'کرمان موتور' => 'car-side',
        'مدیران خودرو' => 'building',
        'بهمن موتور' => 'truck',
        'پارس خودرو' => 'caravan',
        'موتور سیکلت' => 'motorcycle',
        'وارداتی جدید' => 'globe',
        'وانت و پیکاپ' => 'truck-pickup',
        'سنگین و نیمه‌سنگین' => 'truck-moving',
        'راه‌سازی و کشاورزی' => 'tractor',
        'اتوبوس و مینی‌بوس' => 'bus'
    ];
    
    $groups = [];
    
    foreach ($fixedGroups as $groupName => $icon) {
        $sql = "SELECT COUNT(*) as cnt FROM vehicles WHERE manufacturer_group = :group AND is_deleted = 0";
        $params = [':group' => $groupName];
        $stmt = $db->prepare($sql);
        $stmt->execute($params);
        $row = $stmt->fetch();
        
        $groups[] = [
            'name' => $groupName,
            'icon' => $icon,
            'count' => $row['cnt']
        ];
    }
    
    $sql = "SELECT DISTINCT manufacturer_group FROM vehicles WHERE manufacturer_group NOT IN ('" . implode("','", array_keys($fixedGroups)) . "') AND is_deleted = 0";
    $stmt = $db->prepare($sql);
    $stmt->execute();
    $otherGroups = $stmt->fetchAll();
    
    $otherCount = 0;
    foreach ($otherGroups as $og) {
        $groupName = $og['manufacturer_group'];
        $sql = "SELECT COUNT(*) as cnt FROM vehicles WHERE manufacturer_group = :group AND is_deleted = 0";
        $params = [':group' => $groupName];
        if (!$isAdmin) {
            $sql .= " AND (created_by = :user_id OR is_seed = 1)";
            $params[':user_id'] = $userId;
        }
        $stmt = $db->prepare($sql);
        $stmt->execute($params);
        $row = $stmt->fetch();
        $otherCount += $row['cnt'];
    }
    
    if ($otherCount > 0 || !empty($otherGroups)) {
        $groups[] = [
            'name' => 'سایر گروه ها',
            'icon' => 'ellipsis-h',
            'count' => $otherCount
        ];
    }
    
    // محاسبه تعداد تصاویر برای مستندات تصویری
    if (!$isAdmin) {
        $sql = "SELECT COUNT(*) as cnt FROM vehicle_media vm 
                LEFT JOIN users u ON vm.created_by = u.id 
                WHERE vm.created_by = :user_id OR u.role = 'admin'";
        $stmt = $db->prepare($sql);
        $stmt->execute([':user_id' => $userId]);
    } else {
        $sql = "SELECT COUNT(*) as cnt FROM vehicle_media";
        $stmt = $db->prepare($sql);
        $stmt->execute();
    }
    $row = $stmt->fetch();
    $galleryCount = $row['cnt'];

    $pendingImagesCount = 0;
    if ($isAdmin) {
        try {
            // اگه ستون is_approved وجود داره، استفاده کن
            $stmt = $db->query("SHOW COLUMNS FROM vehicle_media LIKE 'is_approved'");
            if ($stmt->rowCount() > 0) {
                $stmt = $db->prepare("SELECT COUNT(*) as cnt FROM vehicle_media WHERE is_approved = 0");
                $stmt->execute();
                $pendingImagesCount = (int)($stmt->fetch()['cnt'] ?? 0);
            } else {
                // اگه ستون نبود، همه تصاویر رو در انتظار در نظر بگیر
                $stmt = $db->prepare("SELECT COUNT(*) as cnt FROM vehicle_media");
                $stmt->execute();
                $pendingImagesCount = (int)($stmt->fetch()['cnt'] ?? 0);
            }
        } catch (Exception $e) { $pendingImagesCount = 0; }
    }
    // ✅ تعداد تصاویر جدید (24 ساعت اخیر) برای ادمین
    $newImagesCount = 0;
    if ($isAdmin) {
        try {
            $stmt = $db->prepare("SELECT COUNT(*) as cnt FROM vehicle_media WHERE created_at >= DATE_SUB(NOW(), INTERVAL 24 HOUR)");
            $stmt->execute();
            $newImagesCount = (int)($stmt->fetch()['cnt'] ?? 0);
        } catch (Exception $e) { $newImagesCount = 0; }
    }
    
    // ✅ تعداد دانستنی‌های در انتظار (فقط ادمین)
    $pendingKnowledgeCount = 0;
    if ($isAdmin) {
        try {
            $stmt = $db->prepare("SELECT COUNT(*) as cnt FROM knowledge WHERE status = 'pending'");
            $stmt->execute();
            $row = $stmt->fetch();
            $pendingKnowledgeCount = $row['cnt'];
        } catch (Exception $e) { $pendingKnowledgeCount = 0; }
    }
    
    // کارت مدیریت دانستنی‌های در انتظار
    if ($isAdmin) {
        $groups[] = [
            'name' => 'دانستنی‌های در انتظار',
            'icon' => 'lightbulb',
            'count' => $pendingKnowledgeCount,
            'alwaysShow' => true
        ];
    }
    
    $groups[] = [
        'name' => 'ثبت تصاویر',
        'icon' => 'camera',
        'count' => 0
    ];
    
    // ✅ کارت مستندات تصویری با شمارش تصاویر در انتظار
    $groups[] = [
        'name' => 'مستندات تصویری',
        'icon' => 'images',
        'count' => $galleryCount,
        'pendingCount' => $pendingImagesCount,
        'isNew' => ($newImagesCount > 0 || $pendingImagesCount > 0)
    ];
    
    echo json_encode(['success' => true, 'data' => $groups]);
    exit;
}

if ($action === 'getGroupCars') {
    $group = $_GET['group'] ?? '';
    
    if (!$group) {
        echo json_encode(['success' => false, 'message' => 'گروه نامعتبر']);
        exit;
    }
    
    $fixedGroups = ['ایران خودرو', 'سایپا', 'کرمان موتور', 'مدیران خودرو', 'بهمن موتور', 'پارس خودرو', 'موتور سیکلت', 'وارداتی جدید', 'وانت و پیکاپ'];
    
    if ($group === 'سایر گروه‌ها') {
        $placeholders = rtrim(str_repeat('?,', count($fixedGroups)), ',');
        $sql = "SELECT v.*, u.username as created_by_username 
                FROM vehicles v 
                LEFT JOIN users u ON v.created_by = u.id 
                WHERE v.manufacturer_group NOT IN ($placeholders) AND v.is_deleted = 0";
        $params = $fixedGroups;
    } else {
        $sql = "SELECT v.*, u.username as created_by_username 
                FROM vehicles v 
                LEFT JOIN users u ON v.created_by = u.id 
                WHERE v.manufacturer_group = ? AND v.is_deleted = 0";
        $params = [$group];
    }
    
    $sql .= " ORDER BY v.id DESC";
    
    $stmt = $db->prepare($sql);
    $stmt->execute($params);
    $cars = $stmt->fetchAll();
    
    echo json_encode(['success' => true, 'data' => $cars]);
    exit;
}

if ($action === 'getVehicle') {
    $id = $_GET['id'] ?? 0;
    
    $stmt = $db->prepare("SELECT * FROM vehicles WHERE id = :id AND is_deleted = 0");
    $stmt->execute([':id' => $id]);
    $vehicle = $stmt->fetch();
    
    if (!$vehicle) {
        echo json_encode(['success' => false, 'message' => 'خودرو یافت نشد']);
        exit;
    }
    
    if (!$isAdmin && $vehicle['created_by'] != $userId && $vehicle['is_seed'] != 1) {
        echo json_encode(['success' => false, 'message' => 'دسترسی غیرمجاز']);
        exit;
    }
    
    echo json_encode(['success' => true, 'data' => $vehicle]);
    exit;
}

if ($action === 'saveVehicle') {
    $id = $_POST['id'] ?? 0;
    
    $data = [
        'manufacturer_group' => $_POST['manufacturer_group'] ?? '',
        'car_name' => $_POST['car_name'] ?? '',
        'car_model' => $_POST['car_model'] ?? '',
        'engine_number_location' => $_POST['engine_number_location'] ?? '',
        'engine_number_format' => $_POST['engine_number_format'] ?? '',
        'chassis_number_location' => $_POST['chassis_number_location'] ?? '',
        'chassis_number_format' => $_POST['chassis_number_format'] ?? '',
        'specs_plate_location' => $_POST['specs_plate_location'] ?? '',
        'chassis_plate_location' => $_POST['chassis_plate_location'] ?? '',
        'label_location' => $_POST['label_location'] ?? '',
        'vin_location' => $_POST['vin_location'] ?? '',
        'other_notes' => $_POST['other_notes'] ?? ''
    ];
    
    if (empty($data['manufacturer_group']) || empty($data['car_name'])) {
        echo json_encode(['success' => false, 'message' => 'لطفاً گروه و نام خودرو را وارد کنید']);
        exit;
    }
    
    $now = date('Y-m-d H:i:s');
    
    if ($id > 0) {
        $sql = "UPDATE vehicles SET 
            manufacturer_group = :manufacturer_group,
            car_name = :car_name,
            car_model = :car_model,
            engine_number_location = :engine_number_location,
            engine_number_format = :engine_number_format,
            chassis_number_location = :chassis_number_location,
            chassis_number_format = :chassis_number_format,
            specs_plate_location = :specs_plate_location,
            chassis_plate_location = :chassis_plate_location,
            label_location = :label_location,
            vin_location = :vin_location,
            other_notes = :other_notes,
            updated_at = :updated_at
            WHERE id = :id";
        $data['id'] = $id;
        $data['updated_at'] = $now;
        $stmt = $db->prepare($sql);
        $stmt->execute($data);
        echo json_encode(['success' => true, 'message' => 'خودرو ویرایش شد']);
    } else {
        $data['created_by'] = $userId;
        $data['created_by_username'] = $currentUser;
        $data['is_seed'] = $isAdmin ? 1 : 0;
        $data['created_at'] = $now;
        $data['updated_at'] = $now;
        $data['original_manufacturer_group'] = $data['manufacturer_group'];
        $data['source_timestamp'] = date('c');
        $data['source_user_id'] = '';
        $data['source_user_phone'] = '';
        $data['source_id'] = 0;
        
        $sql = "INSERT INTO vehicles (
            manufacturer_group, original_manufacturer_group, car_name, car_model,
            engine_number_location, engine_number_format, chassis_number_location,
            chassis_number_format, specs_plate_location, chassis_plate_location,
            label_location, vin_location, other_notes, source_timestamp,
            source_user_id, source_user_phone, source_id, created_by,
            created_by_username, is_seed, created_at, updated_at
        ) VALUES (
            :manufacturer_group, :original_manufacturer_group, :car_name, :car_model,
            :engine_number_location, :engine_number_format, :chassis_number_location,
            :chassis_number_format, :specs_plate_location, :chassis_plate_location,
            :label_location, :vin_location, :other_notes, :source_timestamp,
            :source_user_id, :source_user_phone, :source_id, :created_by,
            :created_by_username, :is_seed, :created_at, :updated_at
        )";
        $stmt = $db->prepare($sql);
        $stmt->execute($data);
        echo json_encode(['success' => true, 'message' => 'خودرو اضافه شد']);
    }
    exit;
}

if ($action === 'deleteVehicle') {
    $id = $_POST['id'] ?? 0;
    
    $stmt = $db->prepare("UPDATE vehicles SET is_deleted = 1, deleted_at = :deleted_at WHERE id = :id AND (created_by = :user_id OR :is_admin = 1)");
    $stmt->execute([':id' => $id, ':user_id' => $userId, ':is_admin' => $isAdmin ? 1 : 0, ':deleted_at' => date('Y-m-d H:i:s')]);
    
    echo json_encode(['success' => true, 'message' => 'خودرو حذف شد']);
    exit;
}

if ($action === 'getGallery') {
    // ✅ بررسی وجود ستون is_approved
    $hasIsApproved = false;
    try {
        $stmt = $db->query("SHOW COLUMNS FROM vehicle_media LIKE 'is_approved'");
        $hasIsApproved = $stmt->rowCount() > 0;
    } catch (Exception $e) { $hasIsApproved = false; }
    
    // ✅ اگه ستون نیست، خودش رو بساز
    if (!$hasIsApproved) {
        try {
            $db->exec("ALTER TABLE vehicle_media ADD COLUMN is_approved TINYINT(1) NOT NULL DEFAULT 0");
            $db->exec("ALTER TABLE vehicle_media ADD COLUMN approved_at DATETIME NULL");
            $db->exec("ALTER TABLE vehicle_media ADD COLUMN approved_by BIGINT UNSIGNED NULL");
            // همه تصاویر قبلی رو تایید شده کن
            $db->exec("UPDATE vehicle_media SET is_approved = 1, approved_at = NOW()");
            $hasIsApproved = true;
        } catch (Exception $e) {}
    }
    
    $sql = "SELECT vm.*, u.username as created_by_username 
            FROM vehicle_media vm 
            LEFT JOIN users u ON vm.created_by = u.id 
            WHERE 1=1";
    
    if ($isAdmin) {
        // ادمین همه تصاویر رو می‌بینه
        // (هیچ فیلتری اعمال نمی‌شه)
    } else if ($userId) {
        // کاربر عادی: تصاویر تاییدشده‌ی عمومی + تصاویر تاییدشده‌ی خودش
        $sql .= " AND (
            (vm.is_public = 1 AND vm.is_approved = 1) 
            OR (vm.created_by = " . intval($userId) . ")
        )";
    } else {
        // بدون لاگین: فقط عمومی تاییدشده
        $sql .= " AND vm.is_public = 1 AND vm.is_approved = 1";
    }
    
    $sql .= " ORDER BY vm.id DESC";
    
    $stmt = $db->prepare($sql);
    $stmt->execute();
    
    $images = $stmt->fetchAll(PDO::FETCH_ASSOC);
    
    // ✅ اضافه کردن فیلدهای محاسباتی
    $now = time();
    foreach ($images as &$img) {
        $created = strtotime($img['created_at'] ?? '');
        $img['is_new'] = ($created && ($now - $created) <= 86400) ? 1 : 0;
        $img['is_approved'] = isset($img['is_approved']) ? (int)$img['is_approved'] : 0;
    }
    unset($img);
    
    echo json_encode(['success' => true, 'data' => $images]);
    exit;
}

if ($action === 'get_wallet') {
    $db->exec("CREATE TABLE IF NOT EXISTS wallets (user_id INT PRIMARY KEY, balance BIGINT NOT NULL DEFAULT 0, last_monthly_charge DATETIME NULL, updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP)");
    $db->exec("CREATE TABLE IF NOT EXISTS wallet_transactions (id INT AUTO_INCREMENT PRIMARY KEY, user_id INT NOT NULL, amount BIGINT NOT NULL, type VARCHAR(24) NOT NULL, status VARCHAR(24) NOT NULL DEFAULT 'pending', receipt MEDIUMTEXT NULL, created_at DATETIME NOT NULL, processed_at DATETIME NULL, INDEX(user_id), INDEX(status))");
    $db->prepare("INSERT IGNORE INTO wallets (user_id, balance) VALUES (:user_id, 0)")->execute([':user_id' => $userId]);
    $stmt = $db->prepare("SELECT balance, last_monthly_charge FROM wallets WHERE user_id = :user_id");
    $stmt->execute([':user_id' => $userId]);
    $wallet = $stmt->fetch(PDO::FETCH_ASSOC);
    $lastCharge = $wallet['last_monthly_charge'] ?? null;
    if ($lastCharge === null) {
        $db->prepare("UPDATE wallets SET last_monthly_charge = NOW() WHERE user_id = :user_id")->execute([':user_id' => $userId]);
    } elseif (strtotime($lastCharge . ' +30 days') <= time()) {
        if (intval($wallet['balance']) >= 50000) {
            $db->beginTransaction();
            $db->prepare("UPDATE wallets SET balance = balance - 50000, last_monthly_charge = NOW() WHERE user_id = :user_id")->execute([':user_id' => $userId]);
            $db->prepare("INSERT INTO wallet_transactions (user_id, amount, type, status, created_at, processed_at) VALUES (:user_id, -50000, 'monthly_fee', 'approved', NOW(), NOW())")->execute([':user_id' => $userId]);
            $db->commit();
        } else {
            $db->prepare("UPDATE wallets SET last_monthly_charge = NOW() WHERE user_id = :user_id")->execute([':user_id' => $userId]);
        }
    }
    $stmt = $db->prepare("SELECT balance FROM wallets WHERE user_id = :user_id");
    $stmt->execute([':user_id' => $userId]);
    $balance = intval($stmt->fetchColumn());
    // افزودن ستون‌های سازگار با نسخه‌های قبلی
    $columns = ['mobile' => "ALTER TABLE wallet_transactions ADD COLUMN mobile VARCHAR(20) NULL",
                'tracking_code' => "ALTER TABLE wallet_transactions ADD COLUMN tracking_code CHAR(6) NULL"];
    foreach ($columns as $column => $sql) {
        $check = $db->query("SHOW COLUMNS FROM wallet_transactions LIKE " . $db->quote($column));
        if ($check->rowCount() === 0) $db->exec($sql);
    }
    // کد پیگیری شش‌رقمی برای تراکنش‌های قدیمی فاقد کد
    $missingCodes = $db->prepare("SELECT id FROM wallet_transactions WHERE tracking_code IS NULL OR tracking_code = ''");
    $missingCodes->execute();
    foreach ($missingCodes->fetchAll(PDO::FETCH_COLUMN) as $transactionId) {
        do {
            $code = (string) random_int(100000, 999999);
            $exists = $db->prepare("SELECT 1 FROM wallet_transactions WHERE tracking_code = :code LIMIT 1");
            $exists->execute([':code' => $code]);
        } while ($exists->fetchColumn());
        $db->prepare("UPDATE wallet_transactions SET tracking_code = :code WHERE id = :id AND (tracking_code IS NULL OR tracking_code = '')")->execute([':code' => $code, ':id' => $transactionId]);
    }
    $stmt = $db->prepare("SELECT id, amount, type, status, created_at, mobile, tracking_code FROM wallet_transactions WHERE user_id = :user_id ORDER BY id DESC LIMIT 100");
    $stmt->execute([':user_id' => $userId]);
    echo json_encode(['success' => true, 'balance' => $balance, 'sale_contract_price' => (int)getSetting('sale_contract_price', '0'), 'transactions' => $stmt->fetchAll(PDO::FETCH_ASSOC)]);
    exit;
}

if ($action === 'submit_wallet_charge') {
    $db->exec("CREATE TABLE IF NOT EXISTS wallets (user_id INT PRIMARY KEY, balance BIGINT NOT NULL DEFAULT 0, last_monthly_charge DATETIME NULL, updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP)");
    $db->exec("CREATE TABLE IF NOT EXISTS wallet_transactions (id INT AUTO_INCREMENT PRIMARY KEY, user_id INT NOT NULL, amount BIGINT NOT NULL, type VARCHAR(24) NOT NULL, status VARCHAR(24) NOT NULL DEFAULT 'pending', receipt MEDIUMTEXT NULL, created_at DATETIME NOT NULL, processed_at DATETIME NULL, INDEX(user_id), INDEX(status))");
    $amount = intval($_POST['amount'] ?? 0);
    $mobile = preg_replace('/[^0-9]/', '', (string)($_POST['mobile'] ?? ''));
    if ($amount < 50000) { echo json_encode(['success' => false, 'message' => 'حداقل مبلغ شارژ کیف پول ۵۰٬۰۰۰ تومان است']); exit; }
    if ($amount > 1000000) { echo json_encode(['success' => false, 'message' => 'حداکثر مبلغ شارژ کیف پول ۱٬۰۰۰٬۰۰۰ تومان است']); exit; }
    if (!preg_match('/^09[0-9]{9}$/', $mobile)) { echo json_encode(['success' => false, 'message' => 'شماره موبایل معتبر و الزامی است']); exit; }
    $columns = ['mobile' => "ALTER TABLE wallet_transactions ADD COLUMN mobile VARCHAR(20) NULL",
                'tracking_code' => "ALTER TABLE wallet_transactions ADD COLUMN tracking_code CHAR(6) NULL"];
    foreach ($columns as $column => $sql) {
        $check = $db->query("SHOW COLUMNS FROM wallet_transactions LIKE " . $db->quote($column));
        if ($check->rowCount() === 0) $db->exec($sql);
    }
    $trackingCode = (string)random_int(100000, 999999);
    if (!isset($_FILES['receipt']) || $_FILES['receipt']['error'] !== UPLOAD_ERR_OK) { echo json_encode(['success' => false, 'message' => 'تصویر رسید را بارگذاری کنید']); exit; }
    $receipt = 'data:' . ($_FILES['receipt']['type'] ?? 'image/jpeg') . ';base64,' . base64_encode(file_get_contents($_FILES['receipt']['tmp_name']));
    $stmt = $db->prepare("INSERT INTO wallet_transactions (user_id, amount, type, status, receipt, mobile, tracking_code, created_at) VALUES (:user_id, :amount, 'topup', 'pending', :receipt, :mobile, :tracking_code, NOW())");
    $stmt->execute([':user_id' => $userId, ':amount' => $amount, ':receipt' => $receipt, ':mobile' => $mobile, ':tracking_code' => $trackingCode]);
    echo json_encode(['success' => true, 'message' => 'درخواست شارژ ثبت شد. کد پیگیری: ' . $trackingCode, 'tracking_code' => $trackingCode]);
    exit;
}

if ($action === 'delete_wallet_transaction') {
    // پشتیبانی از فرم POST و بدنه JSON برای سازگاری با نسخه‌های مختلف اپ.
    $payload = json_decode(file_get_contents('php://input'), true);
    $id = intval($_POST['id'] ?? ($payload['id'] ?? $_GET['id'] ?? 0));
    if (!$userId || $id <= 0) {
        echo json_encode(['success' => false, 'message' => 'شناسه تراکنش نامعتبر است یا نشست کاربر منقضی شده است']);
        exit;
    }
    try {
        $stmt = $db->prepare("DELETE FROM wallet_transactions WHERE id = :id AND user_id = :user_id");
        $stmt->execute([':id' => $id, ':user_id' => $userId]);
        $deleted = $stmt->rowCount() > 0;
        echo json_encode(['success' => $deleted, 'message' => $deleted ? 'سابقه تراکنش حذف شد' : 'تراکنش یافت نشد یا قبلاً حذف شده است']);
    } catch (Throwable $e) {
        error_log('delete_wallet_transaction: ' . $e->getMessage());
        echo json_encode(['success' => false, 'message' => 'خطا در حذف سابقه تراکنش']);
    }
    exit;
}


if ($action === 'pay_sale_contract') {
    $payload = json_decode(file_get_contents('php://input'), true) ?: [];
    $contractId = intval($payload['id'] ?? $_POST['id'] ?? 0);
    if (!$userId || $contractId <= 0) {
        echo json_encode(['success' => false, 'message' => 'شناسه مبایعه‌نامه نامعتبر است یا نشست کاربر منقضی شده است']);
        exit;
    }

    $requiredAmount = (int)getSetting('sale_contract_price', '0');
    if ($requiredAmount <= 0) {
        echo json_encode(['success' => false, 'code' => 'PRICE_NOT_CONFIGURED', 'message' => 'هزینه ثبت مبایعه‌نامه در پنل مدیریت تنظیم نشده است']);
        exit;
    }

    try {
        $db->exec("CREATE TABLE IF NOT EXISTS wallets (user_id INT PRIMARY KEY, balance BIGINT NOT NULL DEFAULT 0, last_monthly_charge DATETIME NULL, updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP) ENGINE=InnoDB");
        $db->exec("CREATE TABLE IF NOT EXISTS wallet_transactions (id INT AUTO_INCREMENT PRIMARY KEY, user_id INT NOT NULL, amount BIGINT NOT NULL, type VARCHAR(24) NOT NULL, status VARCHAR(24) NOT NULL DEFAULT 'pending', receipt MEDIUMTEXT NULL, created_at DATETIME NOT NULL, processed_at DATETIME NULL, INDEX(user_id), INDEX(status)) ENGINE=InnoDB");
        $columns = [
            'mobile' => "ALTER TABLE wallet_transactions ADD COLUMN mobile VARCHAR(20) NULL",
            'tracking_code' => "ALTER TABLE wallet_transactions ADD COLUMN tracking_code CHAR(6) NULL"
        ];
        foreach ($columns as $column => $sql) {
            $check = $db->query("SHOW COLUMNS FROM wallet_transactions LIKE " . $db->quote($column));
            if ($check->rowCount() === 0) $db->exec($sql);
        }
        $db->exec("CREATE TABLE IF NOT EXISTS sale_contract_payments (
            id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
            contract_id INT NOT NULL,
            user_id INT NOT NULL,
            amount BIGINT NOT NULL,
            tracking_code CHAR(6) NOT NULL,
            paid_at DATETIME NOT NULL,
            UNIQUE KEY uniq_sale_contract_payment (contract_id),
            INDEX idx_sale_contract_payment_user (user_id)
        ) ENGINE=InnoDB");

        $db->beginTransaction();
        $contract = $db->prepare("SELECT id FROM sale_contracts WHERE id = :id AND user_id = :user_id FOR UPDATE");
        $contract->execute([':id' => $contractId, ':user_id' => $userId]);
        if (!$contract->fetchColumn()) {
            $db->rollBack();
            echo json_encode(['success' => false, 'message' => 'مبایعه‌نامه یافت نشد یا دسترسی ندارید']);
            exit;
        }

        $existing = $db->prepare("SELECT amount FROM sale_contract_payments WHERE contract_id = :contract_id AND user_id = :user_id LIMIT 1");
        $existing->execute([':contract_id' => $contractId, ':user_id' => $userId]);
        $alreadyPaid = $existing->fetchColumn();
        if ($alreadyPaid !== false) {
            $balanceQuery = $db->prepare("SELECT balance FROM wallets WHERE user_id = :user_id");
            $balanceQuery->execute([':user_id' => $userId]);
            $currentBalance = (int)($balanceQuery->fetchColumn() ?: 0);
            $db->commit();
            echo json_encode(['success' => true, 'already_paid' => true, 'amount' => (int)$alreadyPaid, 'balance' => $currentBalance, 'message' => 'هزینه این مبایعه‌نامه قبلاً پرداخت شده است']);
            exit;
        }

        $db->prepare("INSERT IGNORE INTO wallets (user_id, balance) VALUES (:user_id, 0)")->execute([':user_id' => $userId]);
        $walletQuery = $db->prepare("SELECT balance FROM wallets WHERE user_id = :user_id FOR UPDATE");
        $walletQuery->execute([':user_id' => $userId]);
        $balance = (int)$walletQuery->fetchColumn();
        if ($balance < $requiredAmount) {
            $db->rollBack();
            echo json_encode([
                'success' => false,
                'code' => 'INSUFFICIENT_BALANCE',
                'required' => $requiredAmount,
                'balance' => $balance,
                'shortage' => $requiredAmount - $balance,
                'message' => 'موجودی کیف پول برای پرداخت هزینه مبایعه‌نامه کافی نیست'
            ]);
            exit;
        }

        $trackingCode = (string)random_int(100000, 999999);
        $db->prepare("UPDATE wallets SET balance = balance - :amount WHERE user_id = :user_id")
           ->execute([':amount' => $requiredAmount, ':user_id' => $userId]);
        $db->prepare("INSERT INTO sale_contract_payments (contract_id, user_id, amount, tracking_code, paid_at) VALUES (:contract_id, :user_id, :amount, :tracking_code, NOW())")
           ->execute([':contract_id' => $contractId, ':user_id' => $userId, ':amount' => $requiredAmount, ':tracking_code' => $trackingCode]);
        $db->prepare("INSERT INTO wallet_transactions (user_id, amount, type, status, mobile, tracking_code, created_at, processed_at) VALUES (:user_id, :amount, 'purchase', 'approved', NULL, :tracking_code, NOW(), NOW())")
           ->execute([':user_id' => $userId, ':amount' => -$requiredAmount, ':tracking_code' => $trackingCode]);
        $newBalance = $balance - $requiredAmount;
        $db->commit();

        echo json_encode(['success' => true, 'amount' => $requiredAmount, 'balance' => $newBalance, 'tracking_code' => $trackingCode, 'message' => 'هزینه ثبت مبایعه‌نامه با موفقیت پرداخت شد']);
    } catch (Throwable $e) {
        if ($db->inTransaction()) $db->rollBack();
        error_log('pay_sale_contract failed: ' . $e->getMessage());
        echo json_encode(['success' => false, 'message' => 'خطا در پرداخت هزینه مبایعه‌نامه']);
    }
    exit;
}

if ($action === 'get_wallet_charges') {
    if (!$isAdmin) { echo json_encode(['success' => false, 'message' => 'دسترسی غیرمجاز']); exit; }
    $db->exec("CREATE TABLE IF NOT EXISTS wallet_transactions (id INT AUTO_INCREMENT PRIMARY KEY, user_id INT NOT NULL, amount BIGINT NOT NULL, type VARCHAR(24) NOT NULL, status VARCHAR(24) NOT NULL DEFAULT 'pending', receipt MEDIUMTEXT NULL, created_at DATETIME NOT NULL, processed_at DATETIME NULL, INDEX(user_id), INDEX(status))");
    $stmt = $db->query("SELECT wt.*, u.username FROM wallet_transactions wt LEFT JOIN users u ON u.id=wt.user_id WHERE wt.type='topup' AND wt.status='pending' ORDER BY wt.id DESC");
    echo json_encode(['success' => true, 'data' => $stmt->fetchAll(PDO::FETCH_ASSOC)]);
    exit;
}

if ($action === 'approve_wallet_charge') {
    if (!$isAdmin) { echo json_encode(['success' => false, 'message' => 'دسترسی غیرمجاز']); exit; }
    $id = intval($_POST['id'] ?? 0);
    $db->beginTransaction();
    $stmt = $db->prepare("SELECT * FROM wallet_transactions WHERE id=:id AND type='topup' AND status='pending' FOR UPDATE");
    $stmt->execute([':id' => $id]);
    $charge = $stmt->fetch(PDO::FETCH_ASSOC);
    if (!$charge) { $db->rollBack(); echo json_encode(['success' => false, 'message' => 'درخواست یافت نشد']); exit; }
    $db->prepare("INSERT IGNORE INTO wallets (user_id, balance) VALUES (:user_id, 0)")->execute([':user_id' => $charge['user_id']]);
    $db->prepare("UPDATE wallets SET balance = balance + :amount WHERE user_id = :user_id")->execute([':amount' => $charge['amount'], ':user_id' => $charge['user_id']]);
    $db->prepare("UPDATE wallet_transactions SET status='approved', processed_at=NOW() WHERE id=:id")->execute([':id' => $id]);
    $db->commit();
    echo json_encode(['success' => true, 'message' => 'موجودی کیف پول شارژ شد']);
    exit;
}

if ($action === 'updateImageVisibility') {
    if (!$isAdmin) { echo json_encode(['success' => false, 'message' => 'دسترسی غیرمجاز']); exit; }
    $id = intval($_POST['id'] ?? 0);
    $isPublic = intval($_POST['is_public'] ?? 0) === 1 ? 1 : 0;
    $stmt = $db->prepare("UPDATE vehicle_media SET is_public = :is_public WHERE id = :id");
    $stmt->execute([':is_public' => $isPublic, ':id' => $id]);
    echo json_encode(['success' => $stmt->rowCount() > 0, 'message' => 'وضعیت انتشار به‌روزرسانی شد']);
    exit;
}

// ============================================================
// ✅ تایید تصویر (فقط ادمین)
// ============================================================
if ($action === 'approve_image') {
    if (!$isAdmin) {
        echo json_encode(['success' => false, 'message' => 'دسترسی غیرمجاز']);
        exit;
    }
    
    $id = intval($_POST['id'] ?? 0);
    if ($id <= 0) {
        echo json_encode(['success' => false, 'message' => 'شناسه نامعتبر است']);
        exit;
    }
    
    try {
        // اطمینان از وجود ستون‌ها
        $stmt = $db->query("SHOW COLUMNS FROM vehicle_media LIKE 'is_approved'");
        if ($stmt->rowCount() == 0) {
            $db->exec("ALTER TABLE vehicle_media ADD COLUMN is_approved TINYINT(1) NOT NULL DEFAULT 0");
            $db->exec("ALTER TABLE vehicle_media ADD COLUMN approved_at DATETIME NULL");
            $db->exec("ALTER TABLE vehicle_media ADD COLUMN approved_by BIGINT UNSIGNED NULL");
        }
        
        $stmt = $db->prepare("UPDATE vehicle_media 
                              SET is_approved = 1, approved_at = NOW(), approved_by = :uid 
                              WHERE id = :id");
        $stmt->execute([':uid' => $userId, ':id' => $id]);
        
        if ($stmt->rowCount() > 0) {
            echo json_encode(['success' => true, 'message' => '✅ تصویر با موفقیت تایید و برای کاربران نمایش داده شد']);
        } else {
            echo json_encode(['success' => false, 'message' => 'تصویر یافت نشد یا قبلاً تایید شده است']);
        }
    } catch (PDOException $e) {
        echo json_encode(['success' => false, 'message' => 'خطا در تایید: ' . $e->getMessage()]);
    }
    exit;
}

// ============================================================
// ✅ رد کردن تصویر (لغو تایید - فقط ادمین)
// ============================================================
if ($action === 'unapprove_image') {
    if (!$isAdmin) {
        echo json_encode(['success' => false, 'message' => 'دسترسی غیرمجاز']);
        exit;
    }
    
    $id = intval($_POST['id'] ?? 0);
    if ($id <= 0) {
        echo json_encode(['success' => false, 'message' => 'شناسه نامعتبر است']);
        exit;
    }
    
    try {
        $stmt = $db->prepare("UPDATE vehicle_media SET is_approved = 0, approved_at = NULL, approved_by = NULL WHERE id = :id");
        $stmt->execute([':id' => $id]);
        
        if ($stmt->rowCount() > 0) {
            echo json_encode(['success' => true, 'message' => 'تصویر از حالت تایید خارج شد']);
        } else {
            echo json_encode(['success' => false, 'message' => 'تصویر یافت نشد']);
        }
    } catch (PDOException $e) {
        echo json_encode(['success' => false, 'message' => 'خطا: ' . $e->getMessage()]);
    }
    exit;
}

if ($action === 'deleteImage') {
    $id = $_POST['id'] ?? 0;
    
    $stmt = $db->prepare("SELECT file_path FROM vehicle_media WHERE id = :id AND (created_by = :user_id OR :is_admin = 1)");
    $stmt->execute([':id' => $id, ':user_id' => $userId, ':is_admin' => $isAdmin ? 1 : 0]);
    $image = $stmt->fetch();
    
    if ($image) {
        $filePath = __DIR__ . $image['file_path'];
        if (file_exists($filePath)) {
            unlink($filePath);
        }
        $stmt = $db->prepare("DELETE FROM vehicle_media WHERE id = :id");
        $stmt->execute([':id' => $id]);
        echo json_encode(['success' => true, 'message' => 'تصویر حذف شد']);
    } else {
        echo json_encode(['success' => false, 'message' => 'تصویر یافت نشد']);
    }
    exit;
}

if ($action === 'submitReceipt') {
    if ($isAdmin) {
        echo json_encode(['success' => false, 'message' => 'فقط کاربران عادی می‌توانند رسید ارسال کنند']);
        exit;
    }
    
    if (!isset($_FILES['receipt']) || $_FILES['receipt']['error'] !== UPLOAD_ERR_OK) {
        echo json_encode(['success' => false, 'message' => 'لطفاً تصویر رسید را انتخاب کنید']);
        exit;
    }
    
    $months = 3;
    $amount = intval(getSetting('monthly_subscription_price', '50000')) * $months;
    $date = date('Y-m-d H:i:s');
    
    $imageData = base64_encode(file_get_contents($_FILES['receipt']['tmp_name']));
    $receiptData = 'data:' . $_FILES['receipt']['type'] . ';base64,' . $imageData;
    
    $stmt = $db->prepare("INSERT INTO receipts (amount, receipt, date, user_mobile, user_name, status, created_at) VALUES (:amount, :receipt, :date, :user_mobile, :user_name, 'pending', :created_at)");
    $stmt->execute([
        ':amount' => $amount,
        ':receipt' => $receiptData,
        ':date' => $date,
        ':user_mobile' => $currentUser,
        ':user_name' => $currentUser,
        ':created_at' => $date
    ]);
    
    echo json_encode(['success' => true, 'message' => 'رسید با موفقیت ارسال شد']);
    exit;
}

if ($action === 'getReceipts') {
    if (!$isAdmin) {
        echo json_encode(['success' => false, 'message' => 'دسترسی غیرمجاز']);
        exit;
    }
    
    $stmt = $db->prepare("SELECT * FROM receipts ORDER BY id DESC");
    $stmt->execute();
    $receipts = $stmt->fetchAll();
    echo json_encode(['success' => true, 'data' => $receipts]);
    exit;
}

if ($action === 'extendSubscription') {
    if (!$isAdmin) {
        echo json_encode(['success' => false, 'message' => 'دسترسی غیرمجاز']);
        exit;
    }
    
    $receiptId = $_POST['receipt_id'] ?? 0;
    $days = intval($_POST['days'] ?? 0);
    
    if ($days <= 0) {
        echo json_encode(['success' => false, 'message' => 'تعداد روز نامعتبر']);
        exit;
    }
    
    $db->beginTransaction();
    
    try {
        $stmt = $db->prepare("SELECT * FROM receipts WHERE id = :id");
        $stmt->execute([':id' => $receiptId]);
        $receipt = $stmt->fetch();
        
        if (!$receipt) {
            throw new Exception('رسید یافت نشد');
        }
        
        $userMobile = $receipt['user_mobile'];
        
        $stmt = $db->prepare("SELECT subscription_expiry_date FROM users WHERE username = :username");
        $stmt->execute([':username' => $userMobile]);
        $user = $stmt->fetch();
        
        $now = new DateTime();
        $now->setTime(0, 0, 0);
        
        if ($user['subscription_expiry_date']) {
            $expiryDate = new DateTime($user['subscription_expiry_date']);
            $expiryDate->setTime(0, 0, 0);
            
            if ($expiryDate >= $now) {
                $newExpiryDate = clone $expiryDate;
                $newExpiryDate->modify("+$days days");
            } else {
                $newExpiryDate = clone $now;
                $newExpiryDate->modify("+$days days");
            }
        } else {
            $newExpiryDate = clone $now;
            $newExpiryDate->modify("+$days days");
        }
        
        $remainingDays = $now->diff($newExpiryDate)->days;
        
        $stmt = $db->prepare("UPDATE users SET subscription_expiry_date = :expiry_date, subscription_status = 'active', remaining_days = :remaining_days WHERE username = :username");
        $stmt->execute([
            ':expiry_date' => $newExpiryDate->format('Y-m-d'),
            ':remaining_days' => $remainingDays,
            ':username' => $userMobile
        ]);
        
        $stmt = $db->prepare("UPDATE receipts SET status = 'approved', processed_at = :processed_at WHERE id = :id");
        $stmt->execute([':processed_at' => date('Y-m-d H:i:s'), ':id' => $receiptId]);
        
        $db->commit();
        echo json_encode(['success' => true, 'message' => 'اشتراک با موفقیت تمدید شد']);
    } catch (Exception $e) {
        $db->rollBack();
        echo json_encode(['success' => false, 'message' => $e->getMessage()]);
    }
    exit;
}

if ($action === 'approve_receipt') {
    if (!$isAdmin) {
        echo json_encode(['success' => false, 'message' => 'دسترسی غیرمجاز']);
        exit;
    }
    
    $jsonData = file_get_contents('php://input');
    $data = json_decode($jsonData, true);
    
    if (!$data) {
        $receiptId = isset($_POST['receipt_id']) ? intval($_POST['receipt_id']) : 0;
        $days = 90;
    } else {
        $receiptId = isset($data['receipt_id']) ? intval($data['receipt_id']) : 0;
        $days = 90;
    }
    
    if ($receiptId <= 0) {
        echo json_encode(['success' => false, 'message' => 'شناسه رسید نامعتبر است']);
        exit;
    }
    
    if ($days <= 0) {
        echo json_encode(['success' => false, 'message' => 'تعداد روز نامعتبر است']);
        exit;
    }
    
    try {
        $db->beginTransaction();
        
        $stmt = $db->prepare("SELECT * FROM receipts WHERE id = :id AND status = 'pending'");
        $stmt->execute([':id' => $receiptId]);
        $receipt = $stmt->fetch();
        
        if (!$receipt) {
            throw new Exception('رسید یافت نشد یا قبلاً تایید شده است');
        }
        
        $userMobile = $receipt['user_mobile'];
        $amount = intval($receipt['amount']);
        
        $stmt = $db->prepare("SELECT setting_value FROM settings WHERE setting_key = 'app_purchase_price' LIMIT 1");
        $stmt->execute();
        $row = $stmt->fetch();
        $appPrice = $row ? intval($row['setting_value']) : 299000;
        
        $stmt = $db->prepare("SELECT setting_value FROM settings WHERE setting_key = 'monthly_subscription_price' LIMIT 1");
        $stmt->execute();
        $row = $stmt->fetch();
        $monthlyPrice = $row ? intval($row['setting_value']) : 50000;
        
        $isAppPurchase = false;
        $addDays = $days;
        
        if (abs($amount - $appPrice) < 1000) {
            $isAppPurchase = true;
        } 
        else if (abs($amount - $monthlyPrice) < 1000) {
            $isAppPurchase = false;
        }
        else if (abs($amount - ($appPrice + $monthlyPrice)) < 1000 || abs($amount - ($appPrice + ($monthlyPrice * 3))) < 1000) {
            $isAppPurchase = true;
            if (abs($amount - ($appPrice + ($monthlyPrice * 3))) < 1000) $addDays = 90;
        }
        else if (abs($amount - ($monthlyPrice * 3)) < 1000) {
            $addDays = 90;
        }
        else {
            $isAppPurchase = false;
        }
        
        $stmt = $db->prepare("SELECT * FROM users WHERE username = :username");
        $stmt->execute([':username' => $userMobile]);
        $user = $stmt->fetch();
        
        if (!$user) {
            throw new Exception('کاربر یافت نشد');
        }
        
        $now = new DateTime();
        $now->setTime(0, 0, 0);
        
        if ($user['subscription_expiry_date']) {
            $expiryDate = new DateTime($user['subscription_expiry_date']);
            $expiryDate->setTime(0, 0, 0);
            
            if ($expiryDate >= $now) {
                $newExpiryDate = clone $expiryDate;
                $newExpiryDate->modify("+$addDays days");
            } else {
                $newExpiryDate = clone $now;
                $newExpiryDate->modify("+$addDays days");
            }
        } else {
            $newExpiryDate = clone $now;
            $newExpiryDate->modify("+$addDays days");
        }
        
        $remainingDays = $now->diff($newExpiryDate)->days;
        
        $sql = "UPDATE users SET 
            subscription_expiry_date = :expiry_date,
            subscription_status = 'active',
            remaining_days = :remaining_days";
        
        $params = [
            ':expiry_date' => $newExpiryDate->format('Y-m-d'),
            ':remaining_days' => $remainingDays,
            ':username' => $userMobile
        ];
        
        if ($isAppPurchase) {
            $sql .= ", app_purchased = :app_purchased";
            $params[':app_purchased'] = 1;
            
            $sql .= ", app_purchase_date = :app_purchase_date";
            $params[':app_purchase_date'] = date('Y-m-d H:i:s');
        }
        
        $sql .= " WHERE username = :username";
        
        $stmt = $db->prepare($sql);
        $stmt->execute($params);
        
        $stmt = $db->prepare("UPDATE receipts SET 
            status = 'approved', 
            processed_at = :processed_at,
            is_viewed = 1
            WHERE id = :id");
        $stmt->execute([
            ':processed_at' => date('Y-m-d H:i:s'),
            ':id' => $receiptId
        ]);
        
        $db->commit();
        
        if ($isAppPurchase) {
            $message = '✅ خرید برنامه تایید شد و ' . $addDays . ' روز به اشتراک اضافه شد.';
        } else {
            $message = '✅ رسید اشتراک تایید شد. ' . $addDays . ' روز به اشتراک اضافه شد.';
        }
        
        echo json_encode([
            'status' => 'success',
            'success' => true,
            'message' => $message,
            'data' => [
                'is_app_purchased' => $isAppPurchase,
                'extended_days' => $addDays,
                'remaining_days' => $remainingDays,
                'expiry_date' => $newExpiryDate->format('Y-m-d')
            ]
        ]);
        
    } catch (Exception $e) {
        $db->rollBack();
        echo json_encode([
            'status' => 'error',
            'success' => false,
            'message' => 'خطا: ' . $e->getMessage()
        ]);
    }
    exit;
}

if ($action === 'markReceiptViewed') {
    if (!$isAdmin) {
        echo json_encode(['success' => false, 'message' => 'دسترسی غیرمجاز']);
        exit;
    }
    
    $receiptId = $_POST['receipt_id'] ?? 0;
    $stmt = $db->prepare("UPDATE receipts SET is_viewed = 1 WHERE id = :id");
    $stmt->execute([':id' => $receiptId]);
    
    echo json_encode(['success' => true]);
    exit;
}

if ($action === 'deleteReceipt') {
    if (!$isAdmin) {
        echo json_encode(['success' => false, 'message' => 'دسترسی غیرمجاز']);
        exit;
    }
    
    $id = $_POST['id'] ?? 0;
    
    $stmt = $db->prepare("DELETE FROM receipts WHERE id = :id");
    $stmt->execute([':id' => $id]);
    
    echo json_encode(['success' => true, 'message' => 'رسید با موفقیت حذف شد']);
    exit;
}

if ($action === 'getUsers') {
    if (!$isAdmin) {
        echo json_encode(['success' => false, 'message' => 'دسترسی غیرمجاز']);
        exit;
    }
    
    $users = [];
    
    try {
        $stmt = $db->prepare("SELECT id, username, `name`, role, is_active, subscription_status, subscription_expiry_date, created_at FROM users ORDER BY id DESC");
        $stmt->execute();
        $users = $stmt->fetchAll();
    } catch (PDOException $e) {
        $stmt = $db->prepare("SELECT id, username, role, is_active, subscription_status, subscription_expiry_date, created_at FROM users ORDER BY id DESC");
        $stmt->execute();
        $tempUsers = $stmt->fetchAll();
        foreach ($tempUsers as $user) {
            $user['name'] = $user['username'];
            $users[] = $user;
        }
    }
    
    $now = new DateTime();
    $now->setTime(0, 0, 0);
    
    $result = [];
    foreach ($users as $user) {
        $remainingDays = 0;
        if ($user['role'] !== 'admin') {
            if ($user['subscription_expiry_date']) {
                $expiry = new DateTime($user['subscription_expiry_date']);
                $expiry->setTime(0, 0, 0);
                $remainingDays = $now <= $expiry ? $now->diff($expiry)->days : 0;
            }
        } else {
            $remainingDays = -1;
        }
        
        $result[] = [
            'id' => $user['id'],
            'username' => $user['username'],
            'name' => isset($user['name']) && $user['name'] !== '' ? $user['name'] : $user['username'],
            'role' => $user['role'],
            'is_active' => (int)$user['is_active'],
            'subscription_status' => $user['subscription_status'] ?? 'active',
            'remaining_days' => $remainingDays,
            'subscription_expiry_date' => $user['subscription_expiry_date'] ?? null,
            'created_at' => $user['created_at'] ?? '-'
        ];
    }
    
    echo json_encode(['success' => true, 'data' => $result]);
    exit;
}

if ($action === 'addUser') {
    if (!$isAdmin) {
        echo json_encode(['success' => false, 'message' => 'دسترسی غیرمجاز']);
        exit;
    }
    
    $username = $_POST['username'] ?? '';
    $name = $_POST['name'] ?? '';
    $password = $_POST['password'] ?? '';
    $role = $_POST['role'] ?? 'user';
    
    if (empty($username)) {
        echo json_encode(['success' => false, 'message' => 'نام کاربری الزامی است']);
        exit;
    }
    
    if ($role === 'user' && !preg_match('/^09[0-9]{9}$/', $username)) {
        echo json_encode(['success' => false, 'message' => 'شماره موبایل نامعتبر است']);
        exit;
    }
    
    if ($role === 'user' && strlen($password) != 4) {
        echo json_encode(['success' => false, 'message' => 'رمز عبور باید ۴ رقم باشد']);
        exit;
    }
    
    if ($role === 'admin' && strlen($password) < 4) {
        echo json_encode(['success' => false, 'message' => 'رمز عبور ادمین باید حداقل ۴ کاراکتر باشد']);
        exit;
    }
    
    $stmt = $db->prepare("SELECT id FROM users WHERE username = :username");
    $stmt->execute([':username' => $username]);
    if ($stmt->fetch()) {
        echo json_encode(['success' => false, 'message' => 'این نام کاربری قبلاً ثبت شده است']);
        exit;
    }
    
    $passwordHash = password_hash($password, PASSWORD_DEFAULT);
    $expiryDate = ($role === 'admin') ? null : date('Y-m-d', strtotime('+90 days'));
    $remainingDays = ($role === 'admin') ? -1 : 90;
    $createdAt = date('Y-m-d H:i:s');
    
    try {
        $stmt = $db->prepare("INSERT INTO users (username, name, password_hash, role, is_active, subscription_expiry_date, remaining_days, subscription_status, created_at) VALUES (:username, :name, :password_hash, :role, 1, :expiry_date, :remaining_days, 'active', :created_at)");
        $stmt->execute([
            ':username' => $username,
            ':name' => $name,
            ':password_hash' => $passwordHash,
            ':role' => $role,
            ':expiry_date' => $expiryDate,
            ':remaining_days' => $remainingDays,
            ':created_at' => $createdAt
        ]);
    } catch (PDOException $e) {
        $stmt = $db->prepare("INSERT INTO users (username, password_hash, role, is_active, subscription_expiry_date, remaining_days, subscription_status, created_at) VALUES (:username, :password_hash, :role, 1, :expiry_date, :remaining_days, 'active', :created_at)");
        $stmt->execute([
            ':username' => $username,
            ':password_hash' => $passwordHash,
            ':role' => $role,
            ':expiry_date' => $expiryDate,
            ':remaining_days' => $remainingDays,
            ':created_at' => $createdAt
        ]);
    }
    
    echo json_encode(['success' => true, 'message' => 'کاربر با موفقیت اضافه شد']);
    exit;
}

if ($action === 'toggleUser') {
    if (!$isAdmin) {
        echo json_encode(['success' => false, 'message' => 'دسترسی غیرمجاز']);
        exit;
    }
    
    $id = $_POST['id'] ?? 0;
    $status = $_POST['status'] ?? 0;
    
    $stmt = $db->prepare("UPDATE users SET is_active = :status WHERE id = :id AND username != 'admin'");
    $stmt->execute([':status' => $status, ':id' => $id]);
    
    echo json_encode(['success' => true]);
    exit;
}

if ($action === 'deleteUser') {
    if (!$isAdmin) {
        echo json_encode(['success' => false, 'message' => 'دسترسی غیرمجاز']);
        exit;
    }
    
    $id = $_POST['id'] ?? 0;
    
    try {
        $db->beginTransaction();
        
        $stmt = $db->prepare("SELECT username FROM users WHERE id = :id");
        $stmt->execute([':id' => $id]);
        $user = $stmt->fetch();
        
        if (!$user) {
            throw new Exception('کاربر یافت نشد');
        }
        
        $username = $user['username'];
        
        $stmt = $db->prepare("DELETE FROM vehicles WHERE created_by = :user_id");
        $stmt->execute([':user_id' => $id]);
        
        $stmt = $db->prepare("DELETE FROM vehicle_media WHERE created_by = :user_id");
        $stmt->execute([':user_id' => $id]);
        
        $stmt = $db->prepare("DELETE FROM receipts WHERE user_mobile = :username");
        $stmt->execute([':username' => $username]);
        
        $stmt = $db->prepare("DELETE FROM tickets WHERE user_mobile = :username");
        $stmt->execute([':username' => $username]);
        
        $stmt = $db->prepare("DELETE FROM users WHERE id = :id AND role != 'admin'");
        $stmt->execute([':id' => $id]);
        
        $db->commit();
        echo json_encode(['success' => true, 'message' => 'کاربر با موفقیت حذف شد']);
        
    } catch (Exception $e) {
        $db->rollBack();
        echo json_encode(['success' => false, 'message' => 'خطا در حذف کاربر: ' . $e->getMessage()]);
    }
    exit;
}

if ($action === 'resetUserPassword') {
    if (!$isAdmin) {
        echo json_encode(['success' => false, 'message' => 'دسترسی غیرمجاز']);
        exit;
    }
    
    $id = $_POST['id'] ?? 0;
    $password = $_POST['password'] ?? '';
    
    $stmt = $db->prepare("SELECT role FROM users WHERE id = :id");
    $stmt->execute([':id' => $id]);
    $user = $stmt->fetch();
    
    if ($user && $user['role'] === 'admin' && !$isSuperAdmin) {
        echo json_encode(['success' => false, 'message' => 'فقط ادمین اصلی می‌تواند رمز ادمین‌ها را تغییر دهد']);
        exit;
    }
    
    $minLength = ($user && $user['role'] === 'admin') ? 4 : 4;
    if (strlen($password) < $minLength) {
        echo json_encode(['success' => false, 'message' => 'رمز باید حداقل ' . $minLength . ' کاراکتر باشد']);
        exit;
    }
    
    $passwordHash = password_hash($password, PASSWORD_DEFAULT);
    $stmt = $db->prepare("UPDATE users SET password_hash = :password_hash WHERE id = :id");
    $stmt->execute([':password_hash' => $passwordHash, ':id' => $id]);
    
    echo json_encode(['success' => true, 'message' => 'رمز کاربر با موفقیت تغییر کرد']);
    exit;
}

if ($action === 'getAdmins') {
    if (!$isAdmin) {
        echo json_encode(['success' => false, 'message' => 'دسترسی غیرمجاز']);
        exit;
    }
    
    $stmt = $db->prepare("SELECT id, username, role, is_active, created_at FROM users WHERE role = 'admin' ORDER BY id ASC");
    $stmt->execute();
    $admins = $stmt->fetchAll();
    
    echo json_encode(['success' => true, 'data' => $admins]);
    exit;
}

if ($action === 'addAdmin') {
    if (!$isSuperAdmin) {
        echo json_encode(['success' => false, 'message' => 'فقط ادمین اصلی می‌تواند ادمین جدید اضافه کند']);
        exit;
    }
    
    $username = $_POST['username'] ?? '';
    $password = $_POST['password'] ?? '';
    
    if (empty($username)) {
        echo json_encode(['success' => false, 'message' => 'نام کاربری ادمین الزامی است']);
        exit;
    }
    
    if (strlen($password) < 4) {
        echo json_encode(['success' => false, 'message' => 'رمز عبور باید حداقل ۴ کاراکتر باشد']);
        exit;
    }
    
    $stmt = $db->prepare("SELECT id FROM users WHERE username = :username");
    $stmt->execute([':username' => $username]);
    if ($stmt->fetch()) {
        echo json_encode(['success' => false, 'message' => 'این نام کاربری قبلاً ثبت شده است']);
        exit;
    }
    
    $passwordHash = password_hash($password, PASSWORD_DEFAULT);
    
    $stmt = $db->prepare("INSERT INTO users (username, password_hash, role, is_active, remaining_days, subscription_status, created_at) VALUES (:username, :password_hash, 'admin', 1, -1, 'active', :created_at)");
    $stmt->execute([
        ':username' => $username,
        ':password_hash' => $passwordHash,
        ':created_at' => date('Y-m-d H:i:s')
    ]);
    
    echo json_encode(['success' => true, 'message' => 'ادمین جدید با موفقیت اضافه شد']);
    exit;
}

if ($action === 'toggleAdminStatus') {
    if (!$isSuperAdmin) {
        echo json_encode(['success' => false, 'message' => 'فقط ادمین اصلی می‌تواند وضعیت ادمین‌ها را تغییر دهد']);
        exit;
    }
    
    $id = $_POST['id'] ?? 0;
    $status = $_POST['status'] ?? 0;
    
    $stmt = $db->prepare("SELECT username FROM users WHERE id = :id AND role = 'admin'");
    $stmt->execute([':id' => $id]);
    $admin = $stmt->fetch();
    
    if ($admin && $admin['username'] === 'admin') {
        echo json_encode(['success' => false, 'message' => 'امکان غیرفعال کردن ادمین اصلی وجود ندارد']);
        exit;
    }
    
    $stmt = $db->prepare("UPDATE users SET is_active = :status WHERE id = :id AND role = 'admin'");
    $stmt->execute([':status' => $status, ':id' => $id]);
    
    echo json_encode(['success' => true, 'message' => 'وضعیت ادمین با موفقیت تغییر کرد']);
    exit;
}

if ($action === 'deleteAdmin') {
    if (!$isSuperAdmin) {
        echo json_encode(['success' => false, 'message' => 'فقط ادمین اصلی می‌تواند ادمین را حذف کند']);
        exit;
    }
    
    $id = $_POST['id'] ?? 0;
    
    $stmt = $db->prepare("SELECT username FROM users WHERE id = :id AND role = 'admin'");
    $stmt->execute([':id' => $id]);
    $admin = $stmt->fetch();
    
    if ($admin && $admin['username'] === 'admin') {
        echo json_encode(['success' => false, 'message' => 'امکان حذف ادمین اصلی وجود ندارد']);
        exit;
    }
    
    $stmt = $db->prepare("DELETE FROM users WHERE id = :id AND role = 'admin'");
    $stmt->execute([':id' => $id]);
    
    echo json_encode(['success' => true, 'message' => 'ادمین با موفقیت حذف شد']);
    exit;
}

if ($action === 'getUnreadTicketsCount') {
    if (!$isAdmin) {
        echo json_encode(['success' => false, 'message' => 'دسترسی غیرمجاز']);
        exit;
    }
    
    $stmt = $db->prepare("SELECT COUNT(*) as count FROM tickets WHERE is_read = 0");
    $stmt->execute();
    $result = $stmt->fetch();
    
    echo json_encode(['success' => true, 'count' => $result['count']]);
    exit;
}

if ($action === 'markTicketAsRead') {
    if (!$isAdmin) {
        echo json_encode(['success' => false, 'message' => 'دسترسی غیرمجاز']);
        exit;
    }
    
    $id = $_POST['id'] ?? 0;
    
    $stmt = $db->prepare("UPDATE tickets SET is_read = 1 WHERE id = :id");
    $stmt->execute([':id' => $id]);
    
    echo json_encode(['success' => true]);
    exit;
}

if ($action === 'getTickets') {
    $isAdminView = $_GET['admin_view'] ?? false;
    
    if ($isAdminView && !$isAdmin) {
        echo json_encode(['success' => false, 'message' => 'دسترسی غیرمجاز']);
        exit;
    }
    
    if ($isAdminView) {
        $stmt = $db->prepare("SELECT * FROM tickets ORDER BY id DESC");
        $stmt->execute();
    } else {
        $stmt = $db->prepare("SELECT * FROM tickets WHERE user_mobile = :user_mobile ORDER BY id DESC");
        $stmt->execute([':user_mobile' => $currentUser]);
    }
    
    $tickets = $stmt->fetchAll();
    echo json_encode(['success' => true, 'data' => $tickets]);
    exit;
}

if ($action === 'submitTicket') {
    $title = $_POST['title'] ?? '';
    $description = $_POST['description'] ?? '';
    
    if (empty($title) || empty($description)) {
        echo json_encode(['success' => false, 'message' => 'عنوان و شرح تیکت الزامی است']);
        exit;
    }
    
    $date = date('Y-m-d H:i:s');
    
    $stmt = $db->prepare("INSERT INTO tickets (title, description, status, user_mobile, user_name, date, created_at) VALUES (:title, :description, 'open', :user_mobile, :user_name, :date, :created_at)");
    $stmt->execute([
        ':title' => $title,
        ':description' => $description,
        ':user_mobile' => $currentUser,
        ':user_name' => $currentUser,
        ':date' => $date,
        ':created_at' => $date
    ]);
    
    echo json_encode(['success' => true, 'message' => 'تیکت با موفقیت ارسال شد']);
    exit;
}

if ($action === 'getTicket') {
    $id = $_GET['id'] ?? 0;
    
    $stmt = $db->prepare("SELECT * FROM tickets WHERE id = :id");
    $stmt->execute([':id' => $id]);
    $ticket = $stmt->fetch();
    
    if (!$ticket) {
        echo json_encode(['success' => false, 'message' => 'تیکت یافت نشد']);
        exit;
    }
    
    if (!$isAdmin && $ticket['user_mobile'] != $currentUser) {
        echo json_encode(['success' => false, 'message' => 'دسترسی غیرمجاز']);
        exit;
    }
    
    $ticket['replies'] = json_decode($ticket['replies'], true) ?: [];
    
    echo json_encode(['success' => true, 'data' => $ticket]);
    exit;
}

if ($action === 'replyTicket') {
    $id = $_POST['id'] ?? 0;
    $replyText = $_POST['reply'] ?? '';
    
    if (empty($replyText)) {
        echo json_encode(['success' => false, 'message' => 'متن پاسخ را وارد کنید']);
        exit;
    }
    
    $stmt = $db->prepare("SELECT * FROM tickets WHERE id = :id");
    $stmt->execute([':id' => $id]);
    $ticket = $stmt->fetch();
    
    if (!$ticket) {
        echo json_encode(['success' => false, 'message' => 'تیکت یافت نشد']);
        exit;
    }
    
    $replies = json_decode($ticket['replies'], true) ?: [];
    $replies[] = [
        'text' => $replyText,
        'userName' => $isAdmin ? 'ادمین' : $currentUser,
        'date' => date('Y-m-d H:i:s')
    ];
    
    $newReplies = json_encode($replies);
    $status = 'replied';
    $isRead = $isAdmin ? 1 : 0;
    
    $stmt = $db->prepare("UPDATE tickets SET replies = :replies, status = :status, is_read = :is_read, updated_at = :updated_at WHERE id = :id");
    $stmt->execute([
        ':replies' => $newReplies,
        ':status' => $status,
        ':is_read' => $isRead,
        ':updated_at' => date('Y-m-d H:i:s'),
        ':id' => $id
    ]);
    
    echo json_encode(['success' => true, 'message' => 'پاسخ با موفقیت ارسال شد']);
    exit;
}

if ($action === 'deleteTicket') {
    $id = $_POST['id'] ?? 0;
    
    if ($isAdmin) {
        $stmt = $db->prepare("DELETE FROM tickets WHERE id = :id");
        $stmt->execute([':id' => $id]);
        echo json_encode(['success' => true, 'message' => 'تیکت با موفقیت حذف شد']);
    } else {
        $stmt = $db->prepare("DELETE FROM tickets WHERE id = :id AND user_mobile = :user_mobile");
        $stmt->execute([':id' => $id, ':user_mobile' => $currentUser]);
        echo json_encode(['success' => true, 'message' => 'تیکت با موفقیت حذف شد']);
    }
    exit;
}

if ($action === 'getUserInfo') {
    $stmt = $db->prepare("SELECT id, username, role, is_active, remaining_days, subscription_expiry_date FROM users WHERE id = :id");
    $stmt->execute([':id' => $userId]);
    $user = $stmt->fetch();
    
    if ($user && $user['role'] !== 'admin') {
        $remainingDays = 0;
        $expiryDate = $user['subscription_expiry_date'] ?? null;
        
        if ($expiryDate) {
            $now = new DateTime();
            $now->setTime(0, 0, 0);
            $expiry = new DateTime($expiryDate);
            $expiry->setTime(0, 0, 0);
            $remainingDays = $now <= $expiry ? $now->diff($expiry)->days : 0;
        }
        
        $status = $remainingDays > 0 ? 'فعال' : 'منقضی شده';
        
        echo json_encode(['success' => true, 'data' => [
            'remaining_days' => $remainingDays,
            'status' => $status,
            'expiry_date' => $expiryDate
        ]]);
    } else {
        echo json_encode(['success' => true, 'data' => [
            'remaining_days' => -1,
            'status' => 'نامحدود',
            'expiry_date' => null
        ]]);
    }
    exit;
}

if ($action === 'savePrices') {
    if (!$isAdmin) {
        echo json_encode(['success' => false, 'message' => 'دسترسی غیرمجاز']);
        exit;
    }
    
    $monthly = $_POST['monthly'] ?? 50000;
    $appPrice = $_POST['app_price'] ?? 299000;
    
    updateSetting('monthly_subscription_price', $monthly);
    updateSetting('app_purchase_price', $appPrice);
    
    echo json_encode(['success' => true, 'message' => 'قیمت‌ها با موفقیت ذخیره شد']);
    exit;
}

if ($action === 'saveCardSettings') {
    if (!$isAdmin) {
        echo json_encode(['success' => false, 'message' => 'دسترسی غیرمجاز']);
        exit;
    }
    
    $cardNumber = $_POST['card_number'] ?? '';
    $cardOwner = $_POST['card_owner'] ?? '';
    
    updateSetting('card_number', $cardNumber);
    updateSetting('card_owner_name', $cardOwner);
    
    echo json_encode(['success' => true, 'message' => 'تنظیمات کارت با موفقیت ذخیره شد']);
    exit;
}

if ($action === 'saveAppearance') {
    if (!$isAdmin) {
        echo json_encode(['success' => false, 'message' => 'دسترسی غیرمجاز']);
        exit;
    }
    
    $primaryColor = $_POST['primary_color'] ?? '#6d28d9';
    $bodyBgColor = $_POST['body_bg_color'] ?? '#f9fafb';
    $cardBgColor = $_POST['card_bg_color'] ?? '#ffffff';
    $cardTextColor = $_POST['card_text_color'] ?? '#111827';
    $fontSize = $_POST['font_size'] ?? '16';
    
    updateSetting('primary_color', $primaryColor);
    updateSetting('body_bg_color', $bodyBgColor);
    updateSetting('card_bg_color', $cardBgColor);
    updateSetting('card_text_color', $cardTextColor);
    updateSetting('font_size_base', $fontSize);
    
    echo json_encode(['success' => true, 'message' => 'تنظیمات ظاهری ذخیره شد']);
    exit;
}

if ($action === 'saveSidebarSettings') {
    if (!$isAdmin) {
        echo json_encode(['success' => false, 'message' => 'دسترسی غیرمجاز']);
        exit;
    }
    
    $sidebarBgColor = $_POST['sidebar_bg_color'] ?? '#6d28d9';
    $sidebarTextColor = $_POST['sidebar_text_color'] ?? '#ffffff';
    
    updateSetting('sidebar_bg_color', $sidebarBgColor);
    updateSetting('sidebar_text_color', $sidebarTextColor);
    
    echo json_encode(['success' => true, 'message' => 'تنظیمات سایدبار ذخیره شد']);
    exit;
}

if ($action === 'saveGridSettings') {
    if (!$isAdmin) {
        echo json_encode(['success' => false, 'message' => 'دسترسی غیرمجاز']);
        exit;
    }
    
    updateSetting('grid_cols_mobile', $_POST['grid_cols_mobile'] ?? '2');
    updateSetting('grid_cols_tablet', $_POST['grid_cols_tablet'] ?? '3');
    updateSetting('grid_cols_desktop', $_POST['grid_cols_desktop'] ?? '6');
    
    echo json_encode(['success' => true, 'message' => 'تنظیمات ستون‌بندی ذخیره شد']);
    exit;
}

if ($action === 'saveIconColors') {
    if (!$isAdmin) {
        echo json_encode(['success' => false, 'message' => 'دسترسی غیرمجاز']);
        exit;
    }
    
    updateSetting('icon_color', $_POST['icon_color'] ?? '#6d28d9');
    updateSetting('card_icon_color', $_POST['card_icon_color'] ?? '#6d28d9');
    
    echo json_encode(['success' => true, 'message' => 'رنگ آیکون‌ها ذخیره شد']);
    exit;
}

if ($action === 'saveVideoUrl') {
    if (!$isAdmin) {
        echo json_encode(['success' => false, 'message' => 'دسترسی غیرمجاز']);
        exit;
    }
    
    $url = $_POST['url'] ?? '';
    updateSetting('intro_video_url', $url);
    
    echo json_encode(['success' => true, 'message' => 'لینک ویدئو ذخیره شد']);
    exit;
}

if ($action === 'uploadVideo') {
    if (!$isAdmin) {
        echo json_encode(['success' => false, 'message' => 'دسترسی غیرمجاز']);
        exit;
    }
    
    if (!isset($_FILES['video']) || $_FILES['video']['error'] !== UPLOAD_ERR_OK) {
        echo json_encode(['success' => false, 'message' => 'لطفاً فایل ویدئو را انتخاب کنید']);
        exit;
    }
    
    $allowedTypes = ['video/mp4', 'video/mpeg', 'video/quicktime', 'video/x-msvideo'];
    if (!in_array($_FILES['video']['type'], $allowedTypes)) {
        echo json_encode(['success' => false, 'message' => 'فرمت فایل مجاز نیست. فقط MP4، MOV، AVI مجاز است']);
        exit;
    }
    
    if ($_FILES['video']['size'] > 50 * 1024 * 1024) {
        echo json_encode(['success' => false, 'message' => 'حجم فایل نباید بیشتر از 50 مگابایت باشد']);
        exit;
    }
    
    $ext = pathinfo($_FILES['video']['name'], PATHINFO_EXTENSION);
    $filename = 'video_demo_' . date('Ymd_His') . '_' . uniqid() . '.' . $ext;
    $uploadPath = UPLOAD_DIR . $filename;
    $webPath = '/uploads/' . $filename;
    
    if (move_uploaded_file($_FILES['video']['tmp_name'], $uploadPath)) {
        updateSetting('demo_video_path', $webPath);
        updateSetting('demo_video_base64', '');
        
        echo json_encode(['success' => true, 'message' => 'ویدئو با موفقیت آپلود شد', 'path' => $webPath]);
    } else {
        echo json_encode(['success' => false, 'message' => 'خطا در آپلود فایل']);
    }
    exit;
}

if ($action === 'deleteVideo') {
    if (!$isAdmin) {
        echo json_encode(['success' => false, 'message' => 'دسترسی غیرمجاز']);
        exit;
    }
    
    $videoPath = getSetting('demo_video_path', '');
    if ($videoPath && file_exists(__DIR__ . $videoPath)) {
        unlink(__DIR__ . $videoPath);
    }
    
    updateSetting('demo_video_path', '');
    updateSetting('demo_video_base64', '');
    
    echo json_encode(['success' => true, 'message' => 'ویدئو با موفقیت حذف شد']);
    exit;
}

if ($action === 'changePassword') {
    $oldPassword = $_POST['old_password'] ?? '';
    $newPassword = $_POST['new_password'] ?? '';
    
    $stmt = $db->prepare("SELECT password_hash FROM users WHERE id = :id");
    $stmt->execute([':id' => $userId]);
    $user = $stmt->fetch();
    
    if (!$user || !password_verify($oldPassword, $user['password_hash'])) {
        echo json_encode(['success' => false, 'message' => 'رمز فعلی اشتباه است']);
        exit;
    }
    
    if (strlen($newPassword) < 4) {
        echo json_encode(['success' => false, 'message' => 'رمز جدید باید حداقل ۴ کاراکتر باشد']);
        exit;
    }
    
    $newHash = password_hash($newPassword, PASSWORD_DEFAULT);
    $stmt = $db->prepare("UPDATE users SET password_hash = :password_hash WHERE id = :id");
    $stmt->execute([':password_hash' => $newHash, ':id' => $userId]);
    
    echo json_encode(['success' => true, 'message' => 'رمز عبور با موفقیت تغییر کرد']);
    exit;
}

if ($action === 'changeAdminPassword') {
    if (!$isAdmin) {
        echo json_encode(['success' => false, 'message' => 'دسترسی غیرمجاز']);
        exit;
    }
    
    $oldPassword = $_POST['old_password'] ?? '';
    $newPassword = $_POST['new_password'] ?? '';
    
    $stmt = $db->prepare("SELECT password_hash FROM users WHERE id = :id");
    $stmt->execute([':id' => $userId]);
    $user = $stmt->fetch();
    
    if (!$user || !password_verify($oldPassword, $user['password_hash'])) {
        echo json_encode(['success' => false, 'message' => 'رمز فعلی اشتباه است']);
        exit;
    }
    
    if (strlen($newPassword) < 4) {
        echo json_encode(['success' => false, 'message' => 'رمز جدید باید حداقل ۴ کاراکتر باشد']);
        exit;
    }
    
    $newHash = password_hash($newPassword, PASSWORD_DEFAULT);
    $stmt = $db->prepare("UPDATE users SET password_hash = :password_hash WHERE id = :id");
    $stmt->execute([':password_hash' => $newHash, ':id' => $userId]);
    
    echo json_encode(['success' => true, 'message' => 'رمز عبور مدیر با موفقیت تغییر کرد']);
    exit;
}

if ($action === 'saveAboutUs') {
    if (!$isAdmin) {
        echo json_encode(['success' => false, 'message' => 'دسترسی غیرمجاز']);
        exit;
    }
    
    $aboutText = $_POST['about_text'] ?? '';
    updateSetting('about_us_text', $aboutText);
    
    echo json_encode(['success' => true, 'message' => 'متن درباره ما ذخیره شد']);
    exit;
}

if ($action === 'backup') {
    if (!$isAdmin) {
        echo json_encode(['success' => false, 'message' => 'دسترسی غیرمجاز']);
        exit;
    }
    
    $data = [];
    $tables = ['users', 'vehicles', 'vehicle_media', 'receipts', 'tickets', 'settings'];
    foreach ($tables as $table) {
        $stmt = $db->prepare("SELECT * FROM $table");
        $stmt->execute();
        $data[$table] = $stmt->fetchAll();
    }
    
    echo json_encode(['success' => true, 'data' => $data]);
    exit;
}

if ($action === 'restore') {
    if (!$isAdmin) {
        echo json_encode(['success' => false, 'message' => 'دسترسی غیرمجاز']);
        exit;
    }
    
    $input = json_decode(file_get_contents('php://input'), true);
    
    if (!$input || !isset($input['data'])) {
        echo json_encode(['success' => false, 'message' => 'فایل پشتیبان نامعتبر است']);
        exit;
    }
    
    $backupData = $input['data'];
    
    try {
        $db->beginTransaction();
        
        $tables = ['users', 'vehicles', 'vehicle_media', 'receipts', 'tickets'];
        foreach ($tables as $table) {
            if (isset($backupData[$table]) && is_array($backupData[$table])) {
                $db->exec("DELETE FROM $table");
                
                foreach ($backupData[$table] as $row) {
                    $columns = array_keys($row);
                    $placeholders = array_map(function($col) { return ':' . $col; }, $columns);
                    
                    $sql = "INSERT INTO $table (" . implode(', ', $columns) . ") VALUES (" . implode(', ', $placeholders) . ")";
                    $stmt = $db->prepare($sql);
                    
                    foreach ($row as $key => $value) {
                        $stmt->bindValue(':' . $key, $value);
                    }
                    $stmt->execute();
                }
            }
        }
        
        if (isset($backupData['settings']) && is_array($backupData['settings'])) {
            foreach ($backupData['settings'] as $row) {
                if (isset($row['setting_key'])) {
                    $stmt = $db->prepare("INSERT OR REPLACE INTO settings (id, setting_key, setting_value, setting_type, created_at, updated_at) 
                                           VALUES (:id, :setting_key, :setting_value, :setting_type, :created_at, :updated_at)");
                    $stmt->execute([
                        ':id' => $row['id'] ?? null,
                        ':setting_key' => $row['setting_key'],
                        ':setting_value' => $row['setting_value'] ?? '',
                        ':setting_type' => $row['setting_type'] ?? 'text',
                        ':created_at' => $row['created_at'] ?? date('Y-m-d H:i:s'),
                        ':updated_at' => $row['updated_at'] ?? date('Y-m-d H:i:s')
                    ]);
                }
            }
        }
        
        $db->commit();
        echo json_encode(['success' => true, 'message' => 'بازیابی با موفقیت انجام شد']);
        
    } catch (Exception $e) {
        $db->rollBack();
        echo json_encode(['success' => false, 'message' => 'خطا در بازیابی: ' . $e->getMessage()]);
    }
    exit;
}

if ($action === 'getSettings') {
    $keys = ['monthly_subscription_price', 'app_purchase_price', 'card_number', 'card_owner_name'];
    $settings = [];
    
    foreach ($keys as $key) {
        $stmt = $db->prepare("SELECT setting_value FROM settings WHERE setting_key = :key LIMIT 1");
        $stmt->execute([':key' => $key]);
        $row = $stmt->fetch();
        $settings[$key] = $row ? $row['setting_value'] : null;
    }
    
    echo json_encode(['success' => true, 'data' => $settings]);
    exit;
}

if ($action === 'getAllVehiclesForSearch') {
    $sql = "SELECT id, manufacturer_group, car_name, car_model, engine_number_location, chassis_number_location FROM vehicles WHERE is_deleted = 0";
    
    if (!$isAdmin) {
        $sql .= " AND (created_by = $userId OR is_seed = 1)";
    }
    
    $stmt = $db->prepare($sql);
    $stmt->execute();
    $cars = $stmt->fetchAll();
    
    echo json_encode(['success' => true, 'data' => $cars]);
    exit;
}

if ($action === 'getAllVehiclesFull') {
    $sql = "SELECT v.*, u.username as created_by_username 
            FROM vehicles v 
            LEFT JOIN users u ON v.created_by = u.id 
            WHERE v.is_deleted = 0";
    
    $sql .= " ORDER BY v.id DESC";
    
    $stmt = $db->prepare($sql);
    $stmt->execute();
    $cars = $stmt->fetchAll();
    
    echo json_encode(['success' => true, 'data' => $cars]);
    exit;
}

// ####################################################################
// ########## بخش مربوط به فرم ارزیابی خسارت ##############
// ####################################################################

if ($action === 'save_damage') {
    $jsonData = file_get_contents('php://input');
    $data = json_decode($jsonData, true);
    
    if (!$data) {
        echo json_encode(['success' => false, 'message' => 'داده‌های ارسالی نامعتبر است']);
        exit;
    }

    $reportId = isset($data['id']) ? intval($data['id']) : 0;
    $reportTable = (($data['report_type'] ?? '') === 'price_drop') ? 'price_drop_reports' : 'damage_reports';

    try {
        if ($reportId > 0) {
            $stmt = $db->prepare("UPDATE {$reportTable} SET 
                case_number = :case_number, report_date = :report_date, attachment = :attachment,
                report_text = :report_text, opinion_text = :opinion_text, expert_signature = :expert_signature,
                expert_field = :expert_field,
                expert_license = :expert_license,
                expert_electronic_signature = :expert_electronic_signature,
                expert_title = :expert_title,
                vehicle_type = :vehicle_type, vehicle_system = :vehicle_system, vehicle_tip = :vehicle_tip,
                police_number = :police_number, engine_no = :engine_no, chassis_no = :chassis_no,
                color = :color, axles = :axles, model = :model,
                damage_parts = :damage_parts, price_drop = :price_drop,
                market_value = :market_value, letterhead_logo = :letterhead_logo, pdf_base64 = :pdf_base64
                WHERE id = :id AND user_id = :user_id");
                
            $stmt->execute([
                ':case_number' => $data['case_number'], ':report_date' => $data['report_date'],
                ':attachment' => $data['attachment'], ':report_text' => $data['report_text'],
                ':opinion_text' => $data['opinion_text'], ':expert_signature' => $data['expert_signature'], ':expert_field' => $data['expert_field'] ?? '',
                ':expert_license' => $data['expert_license'] ?? '',
                ':expert_electronic_signature' => $data['expert_electronic_signature'] ?? '0',
                ':expert_title' => $data['expert_title'],
                ':vehicle_type' => $data['vehicle_type'], ':vehicle_system' => $data['vehicle_system'],
                ':vehicle_tip' => $data['vehicle_tip'], ':police_number' => $data['police_number'],
                ':engine_no' => $data['engine_no'], ':chassis_no' => $data['chassis_no'],
                ':color' => $data['color'], ':axles' => $data['axles'], ':model' => $data['model'],
                ':damage_parts' => $data['damage_parts'], ':price_drop' => $data['price_drop'],
                ':market_value' => $data['market_value'] ?? '',
                 ':letterhead_logo' => (($data['letterhead_logo'] ?? 'vokala') === 'kj' ? 'kj' : 'vokala'),
                 ':pdf_base64' => $data['pdf_base64'], 
                ':id' => $reportId, ':user_id' => $userId
            ]);
            $message = 'گزارش با موفقیت ویرایش شد';
        } else {
            $stmt = $db->prepare("INSERT INTO {$reportTable} (
                user_id, case_number, report_date, attachment, report_text, opinion_text,
                expert_signature, expert_field, expert_license, expert_electronic_signature, expert_title, vehicle_type, vehicle_system, vehicle_tip, police_number,
                engine_no, chassis_no, color, axles, model, damage_parts, price_drop, market_value, letterhead_logo, pdf_base64
            ) VALUES (
                :user_id, :case_number, :report_date, :attachment, :report_text, :opinion_text,
                :expert_signature, :expert_field, :expert_license, :expert_electronic_signature, :expert_title, :vehicle_type, :vehicle_system, :vehicle_tip, :police_number,
                :engine_no, :chassis_no, :color, :axles, :model, :damage_parts, :price_drop, :market_value, :letterhead_logo, :pdf_base64
            )");
            
            $stmt->execute([
                ':user_id' => $userId, ':case_number' => $data['case_number'],
                ':report_date' => $data['report_date'], ':attachment' => $data['attachment'],
                ':report_text' => $data['report_text'], ':opinion_text' => $data['opinion_text'],
                ':expert_signature' => $data['expert_signature'], ':expert_field' => $data['expert_field'] ?? '', ':expert_license' => $data['expert_license'] ?? '', ':expert_electronic_signature' => $data['expert_electronic_signature'] ?? '0', ':expert_title' => $data['expert_title'],
                ':vehicle_type' => $data['vehicle_type'], ':vehicle_system' => $data['vehicle_system'],
                ':vehicle_tip' => $data['vehicle_tip'], ':police_number' => $data['police_number'],
                ':engine_no' => $data['engine_no'], ':chassis_no' => $data['chassis_no'],
                ':color' => $data['color'], ':axles' => $data['axles'], ':model' => $data['model'],
                ':damage_parts' => $data['damage_parts'], ':price_drop' => $data['price_drop'],
                ':market_value' => $data['market_value'] ?? '',
                ':letterhead_logo' => (($data['letterhead_logo'] ?? 'vokala') === 'kj' ? 'kj' : 'vokala'),
                ':pdf_base64' => $data['pdf_base64']
            ]);
            $reportId = $db->lastInsertId();
            $message = 'گزارش با موفقیت ذخیره شد';
        }

        echo json_encode(['success' => true, 'message' => $message, 'report_id' => $reportId]);

    } catch (Exception $e) {
        echo json_encode(['success' => false, 'message' => 'خطا در ذخیره گزارش: ' . $e->getMessage()]);
    }
    exit;
}

if ($action === 'get_damages') {
    $stmt = $db->prepare("SELECT id, case_number, report_date, created_at, vehicle_type, damage_parts, price_drop, expert_signature 
                          FROM damage_reports WHERE user_id = :user_id ORDER BY created_at DESC");
    $stmt->execute([':user_id' => $userId]);
    echo json_encode(['success' => true, 'reports' => $stmt->fetchAll(PDO::FETCH_ASSOC)]);
    exit;
}

if ($action === 'get_damage_details') {
    $reportId = isset($_GET['id']) ? intval($_GET['id']) : 0;
    if ($reportId == 0) { echo json_encode(['success' => false, 'message' => 'شناسه گزارش ارسال نشده است']); exit; }
    
    $stmt = $db->prepare("SELECT * FROM damage_reports WHERE id = :id AND user_id = :user_id");
    $stmt->execute([':id' => $reportId, ':user_id' => $userId]);
    $report = $stmt->fetch(PDO::FETCH_ASSOC);
    
    if (!$report) { echo json_encode(['success' => false, 'message' => 'گزارش یافت نشد']); exit; }
    echo json_encode(['success' => true, 'report' => $report]);
    exit;
}

if ($action === 'delete_damage') {
    $jsonData = file_get_contents('php://input');
    $data = json_decode($jsonData, true);
    $reportId = isset($data['id']) ? intval($data['id']) : 0;
    
    if ($reportId == 0) { echo json_encode(['success' => false, 'message' => 'شناسه گزارش ارسال نشده است']); exit; }
    
    $stmt = $db->prepare("DELETE FROM damage_reports WHERE id = :id AND user_id = :user_id");
    $stmt->execute([':id' => $reportId, ':user_id' => $userId]);
    
    echo json_encode($stmt->rowCount() > 0 ? ['success' => true, 'message' => 'گزارش حذف شد'] : ['success' => false, 'message' => 'خطا در حذف']);
    exit;
}

if ($action === 'delete_price_drop') {
    $jsonData = file_get_contents('php://input');
    $data = json_decode($jsonData, true);
    $reportId = isset($data['id']) ? intval($data['id']) : 0;
    if ($reportId <= 0) { echo json_encode(['success' => false, 'message' => 'شناسه گزارش ارسال نشده است']); exit; }
    $stmt = $db->prepare("DELETE FROM price_drop_reports WHERE id = :id AND user_id = :user_id");
    $stmt->execute([':id' => $reportId, ':user_id' => $userId]);
    echo json_encode($stmt->rowCount() > 0 ? ['success' => true, 'message' => 'گزارش حذف شد'] : ['success' => false, 'message' => 'خطا در حذف']);
    exit;
}

// Vehicle sale contract archive
if ($action === 'get_sale_contracts') {
    $stmt = $db->prepare('SELECT id, contract_number, seller_name, buyer_name, car_type, car_plate, contract_data, created_at, updated_at FROM sale_contracts WHERE user_id = :user_id ORDER BY updated_at DESC');
    $stmt->execute([':user_id' => $userId]);
    $contracts = [];
    foreach ($stmt->fetchAll(PDO::FETCH_ASSOC) as $row) {
        $payload = json_decode($row['contract_data'], true);
        if (!is_array($payload)) $payload = [];
        $payload['id'] = (string)$row['id'];
        $payload['created_at'] = $row['created_at'];
        $contracts[] = $payload;
    }
    echo json_encode(['success' => true, 'contracts' => $contracts], JSON_UNESCAPED_UNICODE);
    exit;
}

if ($action === 'get_sale_contract_details' || $action === 'get_color_inspection_details') {
    $id = (int)($_GET['id'] ?? 0);
    if ($action === 'get_sale_contract_details') {
        $stmt = $db->prepare('SELECT contract_data AS payload FROM sale_contracts WHERE id=:id AND user_id=:user_id');
        $key = 'contract';
    } else {
        $stmt = $db->prepare('SELECT report_data AS payload FROM color_inspection_reports WHERE id=:id AND user_id=:user_id');
        $key = 'report';
    }
    $stmt->execute([':id'=>$id, ':user_id'=>$userId]);
    $row = $stmt->fetch(PDO::FETCH_ASSOC);
    if (!$row) { echo json_encode(['success'=>false, 'message'=>'گزارش پیدا نشد']); exit; }
    echo json_encode(['success'=>true, $key=>json_decode($row['payload'], true)], JSON_UNESCAPED_UNICODE);
    exit;
}

if ($action === 'save_sale_contract') {
    $data = json_decode(file_get_contents('php://input'), true);
    if (!is_array($data)) { echo json_encode(['success' => false, 'message' => 'داده‌های قرارداد نامعتبر است']); exit; }
    
    foreach (['sellerName', 'buyerName', 'carType', 'totalPriceNum'] as $required) {
        if (empty(trim((string)($data[$required] ?? '')))) { 
            echo json_encode(['success' => false, 'message' => 'فیلدهای اصلی قرارداد کامل نیست', 'missing' => $required]); 
            exit; 
        }
    }
    
    // تصاویر در مبایعه‌نامه اختیاری هستند؛ نبودن یا خالی بودن آن‌ها خطا نیست.
    $images = $data['images'] ?? [];
    if ($images === null) $images = [];
    if (!is_array($images)) { echo json_encode(['success' => false, 'message' => 'آرایه تصاویر نامعتبر است']); exit; }
    if (count($images) > 5) { echo json_encode(['success' => false, 'message' => 'حداکثر پنج تصویر مجاز است']); exit; }

    foreach ($images as $idx => $image) {
        if (!is_string($image) || trim($image) === '') {
            echo json_encode(['success' => false, 'message' => "داده تصویر شماره " . ($idx+1) . " نامعتبر است"]); exit;
        }

        // Flutter currently sends raw Base64; older clients may send a data-URI.
        $cleanImage = preg_replace('#^data:image/[^;]+;base64,#i', '', trim($image));
        $decodedImage = base64_decode($cleanImage, true);
        if ($decodedImage === false || $decodedImage === '') {
            echo json_encode(['success' => false, 'message' => "محتوای تصویر شماره " . ($idx+1) . " معتبر نیست"]); exit;
        }

        $decodedSize = strlen($decodedImage);
        if ($decodedSize > 300000) {
            echo json_encode(['success' => false, 'message' => "حجم تصویر شماره " . ($idx+1) . " بیش از حد مجاز است (" . round($decodedSize/1024) . "KB)"]); exit;
        }

        $imageInfo = @getimagesizefromstring($decodedImage);
        $allowedMimes = ['image/jpeg', 'image/png', 'image/webp'];
        if ($imageInfo === false || !in_array($imageInfo['mime'] ?? '', $allowedMimes, true)) {
            echo json_encode(['success' => false, 'message' => "محتوای تصویر شماره " . ($idx+1) . " معتبر نیست"]); exit;
        }
    }
    
    $signatures = $data['signatures'] ?? [];
    if (!is_array($signatures)) { echo json_encode(['success' => false, 'message' => 'امضاها نامعتبر است']); exit; }
    
    foreach ($signatures as $key => $signature) {
        if (!is_string($signature)) {
            echo json_encode(['success' => false, 'message' => "امضای '$key' نامعتبر است"]); exit;
        }
        
        if (strlen($signature) > 500000) {
            echo json_encode([
                'success' => false, 
                'message' => "امضای '$key' بیش از حد بزرگ است (" . round(strlen($signature)/1024) . "KB)",
                'signature_key' => $key,
                'signature_length' => strlen($signature)
            ]); 
            exit;
        }
        
        $hasPrefix = preg_match('#^data:image/(jpeg|jpg|png|webp);base64,#i', $signature);
        $isRawBase64 = preg_match('#^[A-Za-z0-9+/]+={0,2}$#', $signature);
        
        if (!$hasPrefix && !$isRawBase64) {
            echo json_encode([
                'success' => false, 
                'message' => "امضای '$key' فرمت نامعتبر دارد",
                'signature_key' => $key,
                'signature_preview' => substr($signature, 0, 50)
            ]); 
            exit;
        }
    }
    
    $json = json_encode($data, JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES);
    if ($json === false) {
        echo json_encode(['success' => false, 'message' => 'خطا در تبدیل داده به JSON: ' . json_last_error_msg()]); 
        exit;
    }
    if (strlen($json) > 3000000) {
        echo json_encode([
            'success' => false, 
            'message' => 'حجم اطلاعات قرارداد بیش از حد مجاز است (' . round(strlen($json)/1024) . 'KB)'
        ]); 
        exit;
    }
    
    $id = (int)($data['id'] ?? 0);
    
    try {
        if ($id > 0) {
            $data['id'] = $id;
            $json = json_encode($data, JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES);
            $stmt = $db->prepare('UPDATE sale_contracts SET contract_number=:contract_number,seller_name=:seller_name,buyer_name=:buyer_name,car_type=:car_type,car_plate=:car_plate,contract_data=:contract_data,updated_at=NOW() WHERE id=:id AND user_id=:user_id');
            $stmt->execute([
                ':contract_number'=>$data['contractNumber'] ?? '', 
                ':seller_name'=>$data['sellerName'], 
                ':buyer_name'=>$data['buyerName'], 
                ':car_type'=>$data['carType'], 
                ':car_plate'=>$data['carPlate'] ?? '', 
                ':contract_data'=>$json, 
                ':id'=>$id, 
                ':user_id'=>$userId
            ]);
            if ($stmt->rowCount() === 0) {
                $check = $db->prepare('SELECT id FROM sale_contracts WHERE id=:id AND user_id=:user_id');
                $check->execute([':id'=>$id, ':user_id'=>$userId]);
                if (!$check->fetchColumn()) { 
                    echo json_encode(['success'=>false, 'message'=>'قرارداد یافت نشد']); 
                    exit; 
                }
            }
            echo json_encode(['success'=>true, 'message'=>'مبایعه‌نامه ویرایش شد', 'contract_id'=>$id], JSON_UNESCAPED_UNICODE);
        } else {
            $stmt = $db->prepare('INSERT INTO sale_contracts (user_id,contract_number,seller_name,buyer_name,car_type,car_plate,contract_data,created_at,updated_at) VALUES (:user_id,:contract_number,:seller_name,:buyer_name,:car_type,:car_plate,:contract_data,NOW(),NOW())');
            $stmt->execute([
                ':user_id'=>$userId, 
                ':contract_number'=>$data['contractNumber'] ?? '', 
                ':seller_name'=>$data['sellerName'], 
                ':buyer_name'=>$data['buyerName'], 
                ':car_type'=>$data['carType'], 
                ':car_plate'=>$data['carPlate'] ?? '', 
                ':contract_data'=>$json
            ]);
            $id = (int)$db->lastInsertId();
            echo json_encode(['success'=>true, 'message'=>'مبایعه‌نامه ذخیره شد', 'contract_id'=>$id], JSON_UNESCAPED_UNICODE);
        }
    } catch (PDOException $e) {
        error_log('save_sale_contract failed: '.$e->getMessage());
        echo json_encode([
            'success'=>false, 
            'message'=>'ذخیره مبایعه‌نامه انجام نشد',
            'debug' => $e->getMessage()
        ]);
    }
    exit;
}

if ($action === 'delete_sale_contract') {
    $data = json_decode(file_get_contents('php://input'), true);
    $id = (int)($data['id'] ?? 0);
    if ($id <= 0) { echo json_encode(['success'=>false, 'message'=>'شناسه قرارداد نامعتبر است']); exit; }
    $stmt = $db->prepare('DELETE FROM sale_contracts WHERE id=:id AND user_id=:user_id');
    $stmt->execute([':id'=>$id, ':user_id'=>$userId]);
    echo json_encode($stmt->rowCount() ? ['success'=>true, 'message'=>'قرارداد حذف شد'] : ['success'=>false, 'message'=>'قرارداد یافت نشد']);
    exit;
}

if ($action === 'save_color_inspection') {
    $data = json_decode(file_get_contents('php://input'), true);
    if (!is_array($data)) { echo json_encode(['success'=>false, 'message'=>'اطلاعات فرم رنگ نامعتبر است']); exit; }
    $signatures = $data['signatures'] ?? [];
    if (!is_array($signatures) || empty($signatures['customer'])) { echo json_encode(['success'=>false, 'message'=>'امضای مشتری الزامی است؛ امضای کارشناس اختیاری است']); exit; }
    foreach ($signatures as $signature) {
        if (!is_string($signature) || strlen($signature) > 300000 || !preg_match('#^data:image/(jpeg|png|webp);base64,#', $signature)) {
            echo json_encode(['success'=>false, 'message'=>'امضا نامعتبر یا بیش از حد بزرگ است']); exit;
        }
    }
    $json = json_encode($data, JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES);
    if ($json === false || strlen($json) > 1500000) { echo json_encode(['success'=>false, 'message'=>'حجم گزارش بیش از حد مجاز است']); exit; }
    $id = (int)($data['id'] ?? 0);
    try {
        if ($id > 0) {
            $stmt = $db->prepare('UPDATE color_inspection_reports SET customer_name=:customer_name, vehicle_model=:vehicle_model, report_date=:report_date, report_data=:report_data, updated_at=NOW() WHERE id=:id AND user_id=:user_id');
            $stmt->execute([':customer_name'=>$data['name'] ?? '', ':vehicle_model'=>$data['model'] ?? '', ':report_date'=>$data['tarikh'] ?? '', ':report_data'=>$json, ':id'=>$id, ':user_id'=>$userId]);
            if (!$stmt->rowCount()) {
                $check = $db->prepare('SELECT id FROM color_inspection_reports WHERE id=:id AND user_id=:user_id');
                $check->execute([':id'=>$id, ':user_id'=>$userId]);
                if (!$check->fetchColumn()) { echo json_encode(['success'=>false, 'message'=>'گزارش پیدا نشد']); exit; }
            }
        } else {
            $stmt = $db->prepare('INSERT INTO color_inspection_reports (user_id, customer_name, vehicle_model, report_date, report_data, created_at, updated_at) VALUES (:user_id,:customer_name,:vehicle_model,:report_date,:report_data,NOW(),NOW())');
            $stmt->execute([':user_id'=>$userId, ':customer_name'=>$data['name'] ?? '', ':vehicle_model'=>$data['model'] ?? '', ':report_date'=>$data['tarikh'] ?? '', ':report_data'=>$json]);
            $id = (int)$db->lastInsertId();
        }
        echo json_encode(['success'=>true, 'message'=>'گزارش کارشناسی رنگ در سرور ذخیره شد', 'report_id'=>$id], JSON_UNESCAPED_UNICODE);
    } catch (PDOException $e) {
        error_log('save_color_inspection failed: '.$e->getMessage());
        echo json_encode(['success'=>false, 'message'=>'ذخیره گزارش کارشناسی رنگ انجام نشد']);
    }
    exit;
}

if ($action === 'delete_color_inspection') {
    $data = json_decode(file_get_contents('php://input'), true);
    $id = (int)($data['id'] ?? 0);
    $stmt = $db->prepare('DELETE FROM color_inspection_reports WHERE id=:id AND user_id=:user_id');
    $stmt->execute([':id'=>$id, ':user_id'=>$userId]);
    echo json_encode($stmt->rowCount() ? ['success'=>true, 'message'=>'گزارش حذف شد'] : ['success'=>false, 'message'=>'گزارش پیدا نشد']);
    exit;
}

// ####################################################################
// ########## بخش مربوط به فرم کارشناسی تصادفات ##############
// ####################################################################

if ($action === 'save_accident') {
    $jsonData = file_get_contents('php://input');
    $data = json_decode($jsonData, true);
    
    if (!$data) {
        echo json_encode(['success' => false, 'message' => 'داده‌های ارسالی نامعتبر است']);
        exit;
    }

    $reportId = isset($data['id']) ? intval($data['id']) : 0;

    $guilty1 = isset($data['guilty1']) ? json_encode($data['guilty1']) : '{}';
    $guilty2 = isset($data['guilty2']) ? json_encode($data['guilty2']) : '{}';
    $victim1 = isset($data['victim1']) ? json_encode($data['victim1']) : '{}';
    $victim2 = isset($data['victim2']) ? json_encode($data['victim2']) : '{}';
    $victim3 = isset($data['victim3']) ? json_encode($data['victim3']) : '{}';

    try {
        if ($reportId > 0) {
            $stmt = $db->prepare("UPDATE accident_reports SET 
                case_number = :case_number, 
                report_date = :report_date, 
                attachment = :attachment,
                address = :address,
                time = :time,
                weather = :weather,
                report_text = :report_text,
                brief_description = :brief_description,
                guilty1_data = :guilty1_data,
                guilty2_data = :guilty2_data,
                victim1_data = :victim1_data,
                victim2_data = :victim2_data,
                victim3_data = :victim3_data,
                analysis = :analysis,
                theory = :theory,
                expert_signature = :expert_signature,
                expert_field = :expert_field,
                expert_license = :expert_license,
                expert_electronic_signature = :expert_electronic_signature,
                expert_title = :expert_title,
                letterhead_logo = :letterhead_logo,
                pdf_base64 = :pdf_base64
                WHERE id = :id AND user_id = :user_id");
                
            $stmt->execute([
                ':case_number' => $data['case_number'],
                ':report_date' => $data['report_date'],
                ':attachment' => $data['attachment'],
                ':address' => $data['address'],
                ':time' => $data['time'],
                ':weather' => $data['weather'],
                ':report_text' => $data['report_text'],
                ':brief_description' => isset($data['brief_description']) ? $data['brief_description'] : '',
                ':guilty1_data' => $guilty1,
                ':guilty2_data' => $guilty2,
                ':victim1_data' => $victim1,
                ':victim2_data' => $victim2,
                ':victim3_data' => $victim3,
                ':analysis' => $data['analysis'],
                ':theory' => $data['theory'],
                ':expert_signature' => $data['expert_signature'], ':expert_field' => $data['expert_field'] ?? '',
                ':expert_license' => $data['expert_license'] ?? '',
                ':expert_electronic_signature' => $data['expert_electronic_signature'] ?? '0',
                ':expert_title' => $data['expert_title'],
                ':letterhead_logo' => (($data['letterhead_logo'] ?? 'vokala') === 'kj' ? 'kj' : 'vokala'),
                ':pdf_base64' => $data['pdf_base64'],
                ':id' => $reportId,
                ':user_id' => $userId
            ]);
            $message = 'گزارش با موفقیت ویرایش شد';
        } else {
            $stmt = $db->prepare("INSERT INTO accident_reports (
                user_id, 
                case_number, 
                report_date, 
                attachment,
                address,
                time,
                weather,
                report_text,
                brief_description,
                guilty1_data,
                guilty2_data,
                victim1_data,
                victim2_data,
                victim3_data,
                analysis,
                theory,
                expert_signature,
                expert_field,
                expert_license,
                expert_electronic_signature,
                expert_title,
                letterhead_logo,
                pdf_base64
            ) VALUES (
                :user_id, 
                :case_number, 
                :report_date, 
                :attachment,
                :address,
                :time,
                :weather,
                :report_text,
                :brief_description,
                :guilty1_data,
                :guilty2_data,
                :victim1_data,
                :victim2_data,
                :victim3_data,
                :analysis,
                :theory,
                :expert_signature,
                :expert_field,
                :expert_license,
                :expert_electronic_signature,
                :expert_title,
                :letterhead_logo,
                :pdf_base64
            )");
            
            $stmt->execute([
                ':user_id' => $userId,
                ':case_number' => $data['case_number'],
                ':report_date' => $data['report_date'],
                ':attachment' => $data['attachment'],
                ':address' => $data['address'],
                ':time' => $data['time'],
                ':weather' => $data['weather'],
                ':report_text' => $data['report_text'],
                ':brief_description' => isset($data['brief_description']) ? $data['brief_description'] : '',
                ':guilty1_data' => $guilty1,
                ':guilty2_data' => $guilty2,
                ':victim1_data' => $victim1,
                ':victim2_data' => $victim2,
                ':victim3_data' => $victim3,
                ':analysis' => $data['analysis'],
                ':theory' => $data['theory'],
                ':expert_signature' => $data['expert_signature'], ':expert_field' => $data['expert_field'] ?? '',
                ':expert_license' => $data['expert_license'] ?? '',
                ':expert_electronic_signature' => $data['expert_electronic_signature'] ?? '0',
                ':expert_title' => $data['expert_title'],
                ':letterhead_logo' => (($data['letterhead_logo'] ?? 'vokala') === 'kj' ? 'kj' : 'vokala'),
                ':pdf_base64' => $data['pdf_base64']
            ]);
            $reportId = $db->lastInsertId();
            $message = 'گزارش با موفقیت ذخیره شد';
        }

        echo json_encode(['success' => true, 'message' => $message, 'report_id' => $reportId]);

    } catch (Exception $e) {
        echo json_encode(['success' => false, 'message' => 'خطا در ذخیره گزارش: ' . $e->getMessage()]);
    }
    exit;
}

if ($action === 'get_accidents') {
    $stmt = $db->prepare("SELECT id, case_number, report_date, created_at, address, time, expert_signature 
                          FROM accident_reports WHERE user_id = :user_id ORDER BY created_at DESC");
    $stmt->execute([':user_id' => $userId]);
    echo json_encode(['success' => true, 'reports' => $stmt->fetchAll(PDO::FETCH_ASSOC)]);
    exit;
}

if ($action === 'get_accident_details') {
    $reportId = isset($_GET['id']) ? intval($_GET['id']) : 0;
    if ($reportId == 0) { 
        echo json_encode(['success' => false, 'message' => 'شناسه گزارش ارسال نشده است']); 
        exit; 
    }
    
    $stmt = $db->prepare("SELECT * FROM accident_reports WHERE id = :id AND user_id = :user_id");
    $stmt->execute([':id' => $reportId, ':user_id' => $userId]);
    $report = $stmt->fetch(PDO::FETCH_ASSOC);
    
    if (!$report) { 
        echo json_encode(['success' => false, 'message' => 'گزارش یافت نشد']); 
        exit; 
    }
    
    if (isset($report['guilty1_data'])) $report['guilty1'] = json_decode($report['guilty1_data'], true);
    if (isset($report['guilty2_data'])) $report['guilty2'] = json_decode($report['guilty2_data'], true);
    if (isset($report['victim1_data'])) $report['victim1'] = json_decode($report['victim1_data'], true);
    if (isset($report['victim2_data'])) $report['victim2'] = json_decode($report['victim2_data'], true);
    if (isset($report['victim3_data'])) $report['victim3'] = json_decode($report['victim3_data'], true);
    
    unset($report['guilty1_data']);
    unset($report['guilty2_data']);
    unset($report['victim1_data']);
    unset($report['victim2_data']);
    unset($report['victim3_data']);
    
    echo json_encode(['success' => true, 'report' => $report]);
    exit;
}

if ($action === 'delete_accident') {
    $jsonData = file_get_contents('php://input');
    $data = json_decode($jsonData, true);
    $reportId = isset($data['id']) ? intval($data['id']) : 0;
    
    if ($reportId == 0) { 
        echo json_encode(['success' => false, 'message' => 'شناسه گزارش ارسال نشده است']); 
        exit; 
    }
    
    $stmt = $db->prepare("DELETE FROM accident_reports WHERE id = :id AND user_id = :user_id");
    $stmt->execute([':id' => $reportId, ':user_id' => $userId]);
    
    echo json_encode(
        $stmt->rowCount() > 0 ? 
        ['success' => true, 'message' => 'گزارش حذف شد'] : 
        ['success' => false, 'message' => 'خطا در حذف']
    );
    exit;
}

// ####################################################################
// ########## بخش مربوط به فرم تعیین اصالت خودرو ##############
// ####################################################################

if ($action === 'save_expertise') {
    $jsonData = file_get_contents('php://input');
    $data = json_decode($jsonData, true);
    
    if (!$data) {
        echo json_encode(['success' => false, 'message' => 'داده‌های ارسالی نامعتبر است']);
        exit;
    }

    $reportId = isset($data['id']) ? intval($data['id']) : 0;

    try {
        if ($reportId > 0) {
            $stmt = $db->prepare("UPDATE expertise_reports SET 
                report_title = :report_title, case_number = :case_number, report_date = :report_date, 
                attachment = :attachment, report_text = :report_text, opinion_text = :opinion_text, 
                expert_signature = :expert_signature,
                expert_field = :expert_field, expert_license = :expert_license, expert_electronic_signature = :expert_electronic_signature, expert_title = :expert_title,
                vehicle_type = :vehicle_type, vehicle_system = :vehicle_system, 
                vehicle_tip = :vehicle_tip, police_number = :police_number, engine_no = :engine_no, 
                chassis_no = :chassis_no, color = :color, axles = :axles, model = :model,
                letterhead_logo = :letterhead_logo, pdf_base64 = :pdf_base64
                WHERE id = :id AND user_id = :user_id");
                
            $stmt->execute([
                ':report_title' => $data['report_title'], ':case_number' => $data['case_number'], 
                ':report_date' => $data['report_date'], ':attachment' => $data['attachment'], 
                ':report_text' => $data['report_text'], ':opinion_text' => $data['opinion_text'], 
                ':expert_signature' => $data['expert_signature'], ':expert_field' => $data['expert_field'] ?? '', ':expert_license' => $data['expert_license'] ?? '', ':expert_electronic_signature' => $data['expert_electronic_signature'] ?? '0', ':expert_title' => $data['expert_title'],
                ':vehicle_type' => $data['vehicle_type'], ':vehicle_system' => $data['vehicle_system'], 
                ':vehicle_tip' => $data['vehicle_tip'], ':police_number' => $data['police_number'], 
                ':engine_no' => $data['engine_no'], ':chassis_no' => $data['chassis_no'], 
                ':color' => $data['color'], ':axles' => $data['axles'], ':model' => $data['model'],
                ':letterhead_logo' => (($data['letterhead_logo'] ?? 'vokala') === 'kj' ? 'kj' : 'vokala'),
                ':pdf_base64' => $data['pdf_base64'],
                ':id' => $reportId, ':user_id' => $userId
            ]);
            $message = 'گزارش اصالت با موفقیت ویرایش شد';
        } else {
            $stmt = $db->prepare("INSERT INTO expertise_reports (
                user_id, report_title, case_number, report_date, attachment, report_text, opinion_text,
                expert_signature, expert_field, expert_license, expert_electronic_signature, expert_title, vehicle_type, vehicle_system, vehicle_tip, police_number,
                engine_no, chassis_no, color, axles, model, letterhead_logo, pdf_base64
            ) VALUES (
                :user_id, :report_title, :case_number, :report_date, :attachment, :report_text, :opinion_text,
                :expert_signature, :expert_field, :expert_license, :expert_electronic_signature, :expert_title, :vehicle_type, :vehicle_system, :vehicle_tip, :police_number,
                :engine_no, :chassis_no, :color, :axles, :model, :letterhead_logo, :pdf_base64
            )");
            
            $stmt->execute([
                ':user_id' => $userId, ':report_title' => $data['report_title'], 
                ':case_number' => $data['case_number'], ':report_date' => $data['report_date'], 
                ':attachment' => $data['attachment'], ':report_text' => $data['report_text'], 
                ':opinion_text' => $data['opinion_text'], ':expert_signature' => $data['expert_signature'], ':expert_field' => $data['expert_field'] ?? '', ':expert_license' => $data['expert_license'] ?? '', 
                ':expert_electronic_signature' => $data['expert_electronic_signature'] ?? '0',
                ':expert_title' => $data['expert_title'],
                ':vehicle_type' => $data['vehicle_type'], ':vehicle_system' => $data['vehicle_system'], 
                ':vehicle_tip' => $data['vehicle_tip'], ':police_number' => $data['police_number'], 
                ':engine_no' => $data['engine_no'], ':chassis_no' => $data['chassis_no'], 
                ':color' => $data['color'], ':axles' => $data['axles'], ':model' => $data['model'],
                ':letterhead_logo' => (($data['letterhead_logo'] ?? 'vokala') === 'kj' ? 'kj' : 'vokala'),
                ':pdf_base64' => $data['pdf_base64']
            ]);
            $reportId = $db->lastInsertId();
            $message = 'گزارش اصالت با موفقیت ذخیره شد';
        }

        echo json_encode(['success' => true, 'message' => $message, 'report_id' => $reportId]);

    } catch (Exception $e) {
        echo json_encode(['success' => false, 'message' => 'خطا در ذخیره گزارش: ' . $e->getMessage()]);
    }
    exit;
}

if ($action === 'get_expertises') {
    $stmt = $db->prepare("SELECT id, report_title, case_number, report_date, created_at, vehicle_type, expert_signature 
                          FROM expertise_reports WHERE user_id = :user_id ORDER BY created_at DESC");
    $stmt->execute([':user_id' => $userId]);
    echo json_encode(['success' => true, 'reports' => $stmt->fetchAll(PDO::FETCH_ASSOC)]);
    exit;
}

if ($action === 'get_expertise_details') {
    $reportId = isset($_GET['id']) ? intval($_GET['id']) : 0;
    if ($reportId == 0) { echo json_encode(['success' => false, 'message' => 'شناسه گزارش ارسال نشده است']); exit; }
    
    $stmt = $db->prepare("SELECT * FROM expertise_reports WHERE id = :id AND user_id = :user_id");
    $stmt->execute([':id' => $reportId, ':user_id' => $userId]);
    $report = $stmt->fetch(PDO::FETCH_ASSOC);
    
    if (!$report) { echo json_encode(['success' => false, 'message' => 'گزارش یافت نشد']); exit; }
    echo json_encode(['success' => true, 'report' => $report]);
    exit;
}

if ($action === 'delete_expertise') {
    $jsonData = file_get_contents('php://input');
    $data = json_decode($jsonData, true);
    $reportId = isset($data['id']) ? intval($data['id']) : 0;
    
    if ($reportId == 0) { echo json_encode(['success' => false, 'message' => 'شناسه گزارش ارسال نشده است']); exit; }
    
    $stmt = $db->prepare("DELETE FROM expertise_reports WHERE id = :id AND user_id = :user_id");
    $stmt->execute([':id' => $reportId, ':user_id' => $userId]);
    
    echo json_encode($stmt->rowCount() > 0 ? ['success' => true, 'message' => 'گزارش حذف شد'] : ['success' => false, 'message' => 'خطا در حذف']);
    exit;
}

// ####################################################################
// ########## دریافت تمام گزارش‌های کاربر برای بایگانی ##############
// ####################################################################

if ($action === 'get_all_user_reports') {
    // پاک‌سازی خودکار بایگانی: اطلاعات قدیمی‌تر از ۳۰ روز برای همین کاربر حذف می‌شوند.
    // اجرای پاک‌سازی هنگام دریافت بایگانی، بدون وابستگی به Cron یا درخواست جداگانه.
    $archiveTables = [
        'damage_reports',
        'price_drop_reports',
        'expertise_reports',
        'sale_contracts',
        'color_inspection_reports',
        'accident_reports',
        'inquiry_archive',
        'administrative_letters'
    ];
    foreach ($archiveTables as $archiveTable) {
        try {
            $cleanup = $db->prepare(
                "DELETE FROM {$archiveTable} WHERE user_id = :user_id AND created_at < DATE_SUB(NOW(), INTERVAL 30 DAY)"
            );
            $cleanup->execute([':user_id' => $userId]);
        } catch (Throwable $cleanupError) {
            error_log('Archive 30-day cleanup failed for ' . $archiveTable . ': ' . $cleanupError->getMessage());
        }
    }

    $finalData = [];

    $stmt = $db->prepare("SELECT * FROM damage_reports WHERE user_id = :user_id ORDER BY created_at DESC");
    $stmt->execute([':user_id' => $userId]);
    $damages = $stmt->fetchAll(PDO::FETCH_ASSOC);
    foreach ($damages as $d) {
        $d['type'] = 'خسارت';
        unset($d['pdf_base64']); 
        $finalData[] = $d;
    }

    $stmt = $db->prepare("SELECT * FROM price_drop_reports WHERE user_id = :user_id ORDER BY created_at DESC");
    $stmt->execute([':user_id' => $userId]);
    foreach ($stmt->fetchAll(PDO::FETCH_ASSOC) as $p) {
        $p['type'] = 'افت قیمت';
        unset($p['pdf_base64']);
        $finalData[] = $p;
    }

    $stmt = $db->prepare("SELECT * FROM expertise_reports WHERE user_id = :user_id ORDER BY created_at DESC");
    $stmt->execute([':user_id' => $userId]);
    $expertises = $stmt->fetchAll(PDO::FETCH_ASSOC);
    foreach ($expertises as $e) {
        $e['type'] = 'اصالت';
        unset($e['pdf_base64']);
        $finalData[] = $e;
    }

    $stmt = $db->prepare('SELECT * FROM sale_contracts WHERE user_id = :user_id ORDER BY created_at DESC');
    $stmt->execute([':user_id' => $userId]);
    foreach ($stmt->fetchAll(PDO::FETCH_ASSOC) as $contract) {
        $payload = json_decode($contract['contract_data'], true) ?: [];
        $finalData[] = [
            'id' => (int)$contract['id'], 'type' => 'مبایعه‌نامه',
            'contract_number' => $contract['contract_number'],
            'seller_name' => $contract['seller_name'], 'buyer_name' => $contract['buyer_name'],
            'vehicle_type' => $contract['car_type'], 'police_number' => $contract['car_plate'],
            'total_price' => $payload['totalPriceNum'] ?? '',
            'total_price_words' => $payload['totalPriceWord'] ?? '',
            'report_date' => $payload['contractDate'] ?? $contract['created_at'],
            'created_at' => $contract['created_at'], 'contract_data' => $contract['contract_data'],
        ];
    }

    $stmt = $db->prepare('SELECT * FROM color_inspection_reports WHERE user_id = :user_id ORDER BY created_at DESC');
    $stmt->execute([':user_id' => $userId]);
    foreach ($stmt->fetchAll(PDO::FETCH_ASSOC) as $inspection) {
        $payload = json_decode($inspection['report_data'], true) ?: [];
        $finalData[] = [
            'id' => (int)$inspection['id'], 'type' => 'تشخیص رنگ',
            'expert_signature' => $payload['expertName'] ?? '',
            'attachment' => $payload['pelak'] ?? '',
            'report_date' => $inspection['report_date'],
            'vehicle_type' => $payload['vehicleType'] ?? '',
            'customer_name' => $inspection['customer_name'],
            'created_at' => $inspection['created_at'], 'inspection_data' => $inspection['report_data'],
        ];
    }

    $stmt = $db->prepare("SELECT * FROM accident_reports WHERE user_id = :user_id ORDER BY created_at DESC");
    $stmt->execute([':user_id' => $userId]);
    $accidents = $stmt->fetchAll(PDO::FETCH_ASSOC);
    foreach ($accidents as $a) {
        $a['type'] = 'تصادفات';
        $a['guilty1'] = json_decode($a['guilty1_data'], true) ?? [];
        $a['guilty2'] = json_decode($a['guilty2_data'], true) ?? [];
        $a['victim1'] = json_decode($a['victim1_data'], true) ?? [];
        $a['victim2'] = json_decode($a['victim2_data'], true) ?? [];
        $a['victim3'] = json_decode($a['victim3_data'], true) ?? [];
        unset($a['pdf_base64']);
        unset($a['guilty1_data'], $a['guilty2_data'], $a['victim3_data'], $a['victim1_data'], $a['victim2_data']);
        $finalData[] = $a;
    }

    // Paid/free official inquiry history
    try {
        $stmt = $db->prepare('SELECT id, service_title, amount, status, created_at, input_data, result_data FROM inquiry_archive WHERE user_id = :user_id ORDER BY id DESC');
        $stmt->execute([':user_id' => $userId]);
        foreach ($stmt->fetchAll(PDO::FETCH_ASSOC) as $inquiry) {
            $inquiry['type'] = 'استعلام رسمی';
            $inquiry['report_title'] = $inquiry['service_title'];
            $inquiry['attachment'] = $inquiry['status'];
            $finalData[] = $inquiry;
        }
    } catch (Throwable $e) { error_log('Inquiry archive merge: '.$e->getMessage()); }

    $stmt = $db->prepare("SELECT * FROM administrative_letters WHERE user_id = :user_id ORDER BY created_at DESC");
    $stmt->execute([':user_id' => $userId]);
    foreach ($stmt->fetchAll(PDO::FETCH_ASSOC) as $letter) {
        $letter['type'] = 'مکاتبات اداری';
        $letter['report_title'] = $letter['title'];
        $finalData[] = $letter;
    }

    usort($finalData, function($a, $b) {
        return strtotime($b['created_at']) - strtotime($a['created_at']);
    });

    echo json_encode(['success' => true, 'data' => $finalData]);
    exit;
}

// ============================================================
// ✅ آپلود تصویر با تشخیص چندلایه‌ای MIME
// ============================================================
if ($action === 'uploadImage') {
    $vehicleName = $_POST['vehicle_name'] ?? '';
    $description = $_POST['description'] ?? '';
    $isPublic = 1;
    
    if (!isset($_FILES['image'])) {
        echo json_encode(['success' => false, 'message' => 'فایلی ارسال نشده است', 'debug' => 'no_file_key']);
        exit;
    }
    
    if ($_FILES['image']['error'] !== UPLOAD_ERR_OK) {
        $errMap = [
            UPLOAD_ERR_INI_SIZE => 'حجم فایل بیش از حد مجاز سرور',
            UPLOAD_ERR_FORM_SIZE => 'حجم فایل بیش از حد مجاز فرم',
            UPLOAD_ERR_PARTIAL => 'آپلود ناقص',
            UPLOAD_ERR_NO_FILE => 'فایلی انتخاب نشده',
            UPLOAD_ERR_NO_TMP_DIR => 'پوشه موقت وجود ندارد',
            UPLOAD_ERR_CANT_WRITE => 'خطا در نوشتن فایل',
            UPLOAD_ERR_EXTENSION => 'آپلود توسط افزونه متوقف شد',
        ];
        $errCode = $_FILES['image']['error'];
        echo json_encode([
            'success' => false,
            'message' => $errMap[$errCode] ?? 'خطای ناشناخته در آپلود',
            'error_code' => $errCode
        ]);
        exit;
    }
    
    if (empty($vehicleName)) {
        echo json_encode(['success' => false, 'message' => 'لطفاً نام خودرو را وارد کنید']);
        exit;
    }
    
    $tmpFile = $_FILES['image']['tmp_name'];
    $fileSize = $_FILES['image']['size'];
    $origName = $_FILES['image']['name'];
    
    $maxFileSize = 250 * 1024;
    if ($fileSize > $maxFileSize) {
        echo json_encode([
            'success' => false,
            'message' => 'حجم تصویر بیشتر از 250 کیلوبایت است (حجم فعلی: ' . round($fileSize / 1024, 1) . ' KB)'
        ]);
        exit;
    }
    
    $mimeType = '';
    $detectionMethod = '';
    
    $imageInfo = @getimagesize($tmpFile);
    if ($imageInfo !== false && isset($imageInfo['mime'])) {
        $mimeType = $imageInfo['mime'];
        $detectionMethod = 'getimagesize';
    }
    
    if (empty($mimeType) || $mimeType === 'application/octet-stream') {
        $fh = @fopen($tmpFile, 'rb');
        if ($fh) {
            $header = fread($fh, 16);
            fclose($fh);
            if (strlen($header) >= 3 && substr($header, 0, 3) === "\xFF\xD8\xFF") {
                $mimeType = 'image/jpeg'; $detectionMethod = 'header_jpeg';
            } elseif (strlen($header) >= 8 && substr($header, 0, 8) === "\x89PNG\r\n\x1a\n") {
                $mimeType = 'image/png'; $detectionMethod = 'header_png';
            } elseif (strlen($header) >= 4 && substr($header, 0, 4) === "GIF8") {
                $mimeType = 'image/gif'; $detectionMethod = 'header_gif';
            } elseif (strlen($header) >= 12 && substr($header, 0, 4) === "RIFF" && substr($header, 8, 4) === "WEBP") {
                $mimeType = 'image/webp'; $detectionMethod = 'header_webp';
            }
        }
    }
    
    if (empty($mimeType) || $mimeType === 'application/octet-stream') {
        if (function_exists('finfo_open')) {
            $finfo = finfo_open(FILEINFO_MIME_TYPE);
            if ($finfo) {
                $detected = finfo_file($finfo, $tmpFile);
                finfo_close($finfo);
                if ($detected && $detected !== 'application/octet-stream') {
                    $mimeType = $detected;
                    $detectionMethod = 'finfo';
                }
            }
        }
    }
    
    $normalizeMap = [
        'image/jpg' => 'image/jpeg',
        'image/pjpeg' => 'image/jpeg',
        'image/x-png' => 'image/png',
    ];
    if (isset($normalizeMap[$mimeType])) $mimeType = $normalizeMap[$mimeType];
    
    $allowedTypes = ['image/jpeg', 'image/png', 'image/gif', 'image/webp'];
    
    if (!in_array($mimeType, $allowedTypes)) {
        echo json_encode([
            'success' => false,
            'message' => 'فرمت فایل مجاز نیست. فرمت شناسایی‌شده: ' . ($mimeType ?: 'نامشخص'),
            'debug' => [
                'detected_mime' => $mimeType,
                'method' => $detectionMethod,
                'original_name' => $origName,
                'file_size' => $fileSize,
                'first_bytes' => bin2hex(substr(@file_get_contents($tmpFile, false, null, 0, 16), 0, 16)),
            ]
        ]);
        exit;
    }
    
    if (!$isAdmin) {
        $stmt = $db->prepare("SELECT COUNT(*) as count FROM vehicle_media WHERE created_by = :user_id");
        $stmt->execute([':user_id' => $userId]);
        $result = $stmt->fetch();
        if ($result['count'] >= 250) {
            echo json_encode(['success' => false, 'message' => 'شما به حداکثر تعداد مجاز تصاویر (250 تصویر) رسیده‌اید']);
            exit;
        }
    }
    
    $extMap = ['image/jpeg' => 'jpg', 'image/png' => 'png', 'image/gif' => 'gif', 'image/webp' => 'webp'];
    $ext = $extMap[$mimeType] ?? 'jpg';
    $filename = date('Ymd_His') . '_' . uniqid() . '.' . $ext;
    
    if (!defined('VEHICLE_MEDIA_DIR')) {
        echo json_encode(['success' => false, 'message' => 'پوشه آپلود تعریف نشده است']);
        exit;
    }
    
    if (!is_dir(VEHICLE_MEDIA_DIR)) {
        if (!@mkdir(VEHICLE_MEDIA_DIR, 0755, true)) {
            echo json_encode(['success' => false, 'message' => 'خطا در ایجاد پوشه آپلود']);
            exit;
        }
    }
    
    $uploadFile = VEHICLE_MEDIA_DIR . $filename;
    $webPath = '/uploads/vehicle_media/' . $filename;
    
    if (!move_uploaded_file($tmpFile, $uploadFile)) {
        echo json_encode(['success' => false, 'message' => 'خطا در ذخیره فایل روی سرور']);
        exit;
    }
    
    @chmod($uploadFile, 0644);
    
    try {
        $stmt = $db->prepare("INSERT INTO vehicle_media (
            vehicle_name, description, file_path, original_name, 
            mime_type, file_size, created_by, created_at, is_public
        ) VALUES (
            :vehicle_name, :description, :file_path, :original_name, 
            :mime_type, :file_size, :created_by, :created_at, :is_public
        )");
        $stmt->execute([
            ':vehicle_name' => $vehicleName,
            ':description' => $description,
            ':file_path' => $webPath,
            ':original_name' => $origName,
            ':mime_type' => $mimeType,
            ':file_size' => $fileSize,
            ':created_by' => $userId,
            ':created_at' => date('Y-m-d H:i:s'),
            ':is_public' => $isPublic
        ]);
        
        echo json_encode([
            'success' => true,
            'message' => 'تصویر با موفقیت آپلود شد',
            'file_path' => $webPath,
            'mime_type' => $mimeType
        ]);
    } catch (PDOException $e) {
        @unlink($uploadFile);
        error_log('uploadImage DB error: ' . $e->getMessage());
        echo json_encode([
            'success' => false,
            'message' => 'خطا در ذخیره اطلاعات در دیتابیس',
            'debug' => $e->getMessage()
        ]);
    }
    exit;
}

if ($action === 'save_unverified_car') {
    // ✅ اول POST رو چک کن (چون Flutter با form-urlencoded می‌فرسته)
    $input = null;
    
    if (!empty($_POST)) {
        // POST - form-urlencoded
        $inspectionDate = isset($_POST['inspection_date']) ? trim($_POST['inspection_date']) : '';
        $location = isset($_POST['location']) ? trim($_POST['location']) : '';
        $carName = isset($_POST['car_name']) ? trim($_POST['car_name']) : '';
        $carModel = isset($_POST['car_model']) ? trim($_POST['car_model']) : '';
        $carColor = isset($_POST['car_color']) ? trim($_POST['car_color']) : '';
        $policeNumber = isset($_POST['police_number']) ? trim($_POST['police_number']) : '';
        $engineNumber = isset($_POST['engine_number']) ? trim($_POST['engine_number']) : '';
        $chassisNumber = isset($_POST['chassis_number']) ? trim($_POST['chassis_number']) : '';
        $expertName = isset($_POST['expert_name']) ? trim($_POST['expert_name']) : '';
        $expertPhone = isset($_POST['expert_phone']) ? trim($_POST['expert_phone']) : '';
        $description = isset($_POST['description']) ? trim($_POST['description']) : '';
        $id = isset($_POST['id']) ? intval($_POST['id']) : 0;
        // ✅ is_public از POST خونده می‌شه
        $isPublic = 0; // خودروهای تاییدنشده همیشه خصوصی هستند
        error_log('save_unverified_car [POST]: is_public=' . $isPublic . ' car=' . $carName);
    } else {
        $json = file_get_contents('php://input');
        $input = json_decode($json, true);
        
        if ($input) {
            // JSON
            $inspectionDate = isset($input['inspection_date']) ? trim($input['inspection_date']) : '';
            $location = isset($input['location']) ? trim($input['location']) : '';
            $carName = isset($input['car_name']) ? trim($input['car_name']) : '';
            $carModel = isset($input['car_model']) ? trim($input['car_model']) : '';
            $carColor = isset($input['car_color']) ? trim($input['car_color']) : '';
            $policeNumber = isset($input['police_number']) ? trim($input['police_number']) : '';
            $engineNumber = isset($input['engine_number']) ? trim($input['engine_number']) : '';
            $chassisNumber = isset($input['chassis_number']) ? trim($input['chassis_number']) : '';
            $expertName = isset($input['expert_name']) ? trim($input['expert_name']) : '';
            $expertPhone = isset($input['expert_phone']) ? trim($input['expert_phone']) : '';
            $description = isset($input['description']) ? trim($input['description']) : '';
            $id = isset($input['id']) ? intval($input['id']) : 0;
            $isPublic = 0; // مقدار ارسالی کاربر برای عمومی‌سازی نادیده گرفته می‌شود
            error_log('save_unverified_car [JSON]: is_public=' . $isPublic . ' car=' . $carName);
        } else {
            // GET
            $inspectionDate = isset($_GET['inspection_date']) ? trim($_GET['inspection_date']) : '';
            $location = isset($_GET['location']) ? trim($_GET['location']) : '';
            $carName = isset($_GET['car_name']) ? trim($_GET['car_name']) : '';
            $carModel = isset($_GET['car_model']) ? trim($_GET['car_model']) : '';
            $carColor = isset($_GET['car_color']) ? trim($_GET['car_color']) : '';
            $policeNumber = isset($_GET['police_number']) ? trim($_GET['police_number']) : '';
            $engineNumber = isset($_GET['engine_number']) ? trim($_GET['engine_number']) : '';
            $chassisNumber = isset($_GET['chassis_number']) ? trim($_GET['chassis_number']) : '';
            $expertName = isset($_GET['expert_name']) ? trim($_GET['expert_name']) : '';
            $expertPhone = isset($_GET['expert_phone']) ? trim($_GET['expert_phone']) : '';
            $description = isset($_GET['description']) ? trim($_GET['description']) : '';
            $id = isset($_GET['id']) ? intval($_GET['id']) : 0;
            $isPublic = 0; // خودروهای تاییدنشده همیشه خصوصی هستند
        }
    }
    
    if (empty($carName)) {
        echo json_encode(['success' => false, 'message' => 'لطفاً نام خودرو را وارد کنید']);
        exit;
    }
    
    if (empty($location)) {
        echo json_encode(['success' => false, 'message' => 'لطفاً محل بازدید را وارد کنید']);
        exit;
    }
    
    $now = date('Y-m-d H:i:s');
    
    try {
        if ($id > 0) {
            $sql = "UPDATE unverified_cars SET 
                inspection_date = :inspection_date,
                location = :location,
                car_name = :car_name,
                car_model = :car_model,
                car_color = :car_color,
                police_number = :police_number,
                engine_number = :engine_number,
                chassis_number = :chassis_number,
                expert_name = :expert_name,
                expert_phone = :expert_phone,
                description = :description,
                is_verified = 0,
                is_public = 0,
                updated_at = :updated_at
                WHERE id = :id AND created_by = :user_id";
            
            $stmt = $db->prepare($sql);
            $stmt->execute([
                ':inspection_date' => $inspectionDate,
                ':location' => $location,
                ':car_name' => $carName,
                ':car_model' => $carModel,
                ':car_color' => $carColor,
                ':police_number' => $policeNumber,
                ':engine_number' => $engineNumber,
                ':chassis_number' => $chassisNumber,
                ':expert_name' => $expertName,
                ':expert_phone' => $expertPhone,
                ':description' => $description,
                ':updated_at' => $now,
                ':id' => $id,
                ':user_id' => $userId
            ]);
            
            echo json_encode(['success' => true, 'message' => 'اطلاعات با موفقیت ویرایش شد', 'is_public_saved' => $isPublic]);
        } else {
            $sql = "INSERT INTO unverified_cars (
                inspection_date, location, car_name, car_model, car_color,
                police_number, engine_number, chassis_number, expert_name, expert_phone,
                description, created_by, created_by_username, created_at, updated_at, is_verified, is_public
            ) VALUES (
                :inspection_date, :location, :car_name, :car_model, :car_color,
                :police_number, :engine_number, :chassis_number, :expert_name, :expert_phone,
                :description, :created_by, :created_by_username, :created_at, :updated_at, :is_verified, :is_public
            )";
            
            $stmt = $db->prepare($sql);
            $stmt->execute([
                ':inspection_date' => $inspectionDate,
                ':location' => $location,
                ':car_name' => $carName,
                ':car_model' => $carModel,
                ':car_color' => $carColor,
                ':police_number' => $policeNumber,
                ':engine_number' => $engineNumber,
                ':chassis_number' => $chassisNumber,
                ':expert_name' => $expertName,
                ':expert_phone' => $expertPhone,
                ':description' => $description,
                ':created_by' => $userId,
                ':created_by_username' => $currentUser,
                ':created_at' => $now,
                ':updated_at' => $now,
                ':is_verified' => 0,
                ':is_public' => $isPublic
            ]);
            
            $newId = $db->lastInsertId();
            echo json_encode([
                'success' => true, 
                'message' => 'خودرو با موفقیت ثبت شد', 
                'id' => $newId,
                'is_public_saved' => $isPublic
            ]);
        }
    } catch (PDOException $e) {
        error_log('save_unverified_car error: ' . $e->getMessage());
        echo json_encode(['success' => false, 'message' => 'خطا: ' . $e->getMessage()]);
    }
    exit;
}

if ($action === 'getUnverifiedCars') {
    // همه حساب‌ها، حتی ادمین: خودروهای تاییدنشده فقط برای مالک.
    // خودروهای تاییدشده‌ی عمومی برای همه قابل مشاهده‌اند.
    $stmt = $db->prepare("
        SELECT * FROM unverified_cars
        WHERE created_by = :user_id
        ORDER BY is_verified ASC, id DESC
    ");
    $stmt->execute([':user_id' => $userId]);
    
    $cars = $stmt->fetchAll(PDO::FETCH_ASSOC);
    foreach ($cars as &$car) { unset($car['expert_phone']); }
    unset($car);
    
    echo json_encode(['success' => true, 'data' => $cars]);
    exit;
}

if ($action === 'deleteUnverifiedCar') {
    $id = isset($_POST['id']) ? intval($_POST['id']) : 0;
    
    if ($id <= 0) {
        echo json_encode(['success' => false, 'message' => 'شناسه خودرو نامعتبر است']);
        exit;
    }
    
    try {
        // حذف خودروهای تاییدنشده فقط توسط مالک همان خودرو مجاز است.
        $sql = "DELETE FROM unverified_cars WHERE id = :id AND created_by = :user_id";
        $stmt = $db->prepare($sql);
        $stmt->execute([':id' => $id, ':user_id' => $userId]);
        
        if ($stmt->rowCount() > 0) {
            echo json_encode(['success' => true, 'message' => 'خودرو با موفقیت حذف شد']);
        } else {
            echo json_encode(['success' => false, 'message' => 'خطا در حذف خودرو یا شما دسترسی ندارید']);
        }
    } catch (PDOException $e) {
        echo json_encode(['success' => false, 'message' => 'خطا در حذف: ' . $e->getMessage()]);
    }
    exit;
}
// ============================================================
// ✅ تایید خودروی تایید نشده (فقط ادمین)
// ============================================================
if ($action === 'verifyUnverifiedCar') {
    echo json_encode([
        'success' => false,
        'message' => 'این اطلاعات شخصی است و نیازی به تأیید ادمین ندارد.'
    ]);
    exit;
}
// ============================================================
// بخش دانستنی‌ها
// ============================================================

if ($action === 'delete_knowledge') {
    $id = 0;
    
    $jsonData = file_get_contents('php://input');
    $data = json_decode($jsonData, true);
    
    if ($data && isset($data['id'])) {
        $id = intval($data['id']);
    } else {
        $id = isset($_POST['id']) ? intval($_POST['id']) : 0;
    }
    
    if ($id <= 0) {
        echo json_encode(['success' => false, 'message' => 'شناسه نامعتبر است']);
        exit;
    }
    
    try {
        if ($isAdmin) {
            $stmt = $db->prepare("DELETE FROM knowledge WHERE id = :id");
            $stmt->execute([':id' => $id]);
        } else {
            $stmt = $db->prepare("DELETE FROM knowledge WHERE id = :id AND user_id = :user_id");
            $stmt->execute([':id' => $id, ':user_id' => $userId]);
        }
        
        if ($stmt->rowCount() > 0) {
            echo json_encode(['success' => true, 'message' => 'دانستنی با موفقیت حذف شد']);
        } else {
            echo json_encode(['success' => false, 'message' => 'خطا در حذف یا شما دسترسی ندارید']);
        }
    } catch (PDOException $e) {
        echo json_encode(['success' => false, 'message' => 'خطا در حذف: ' . $e->getMessage()]);
    }
    exit;
}

if ($action === 'get_knowledge_list') {
    $page = isset($_GET['page']) ? intval($_GET['page']) : 1;
    $limit = isset($_GET['limit']) ? intval($_GET['limit']) : 20;
    $offset = ($page - 1) * $limit;
    $category = isset($_GET['category']) ? trim($_GET['category']) : '';
    $search = isset($_GET['search']) ? trim($_GET['search']) : '';
    $filter = isset($_GET['filter']) ? trim($_GET['filter']) : '';
    
    try {
        $whereClause = "";
        
        $conditions = [];
        
        if ($filter === 'my' && $userId) {
            $conditions[] = "k.user_id = " . intval($userId);
        }
        
        if (!empty($category) && $category !== 'همه') {
            $conditions[] = "k.category = '" . addslashes($category) . "'";
        }
        
        if (!empty($search)) {
            $searchEscaped = addslashes($search);
            $conditions[] = "(k.title LIKE '%$searchEscaped%' OR k.content LIKE '%$searchEscaped%' OR k.tags LIKE '%$searchEscaped%')";
        }
        
        if ($isAdmin) {
        } else {
            $conditions[] = "(k.status = 'approved' OR k.user_id = " . intval($userId) . ")";
        }
        
        if (!empty($conditions)) {
            $whereClause = "WHERE " . implode(" AND ", $conditions);
        }
        
        $countSql = "SELECT COUNT(*) as total FROM knowledge k $whereClause";
        $stmt = $db->prepare($countSql);
        $stmt->execute();
        $total = $stmt->fetch()['total'];
        
        $sql = "SELECT k.*, 
                (SELECT COUNT(*) FROM knowledge_likes WHERE knowledge_id = k.id) as like_count,
                (SELECT COUNT(*) FROM knowledge_views WHERE knowledge_id = k.id) as view_count,
                (SELECT COUNT(*) FROM knowledge_likes WHERE knowledge_id = k.id AND user_id = :user_id_param) as user_liked
                FROM knowledge k
                $whereClause
                ORDER BY k.created_at DESC
                LIMIT :limit OFFSET :offset";
        
        $stmt = $db->prepare($sql);
        $stmt->bindValue(':user_id_param', $userId, PDO::PARAM_INT);
        $stmt->bindValue(':limit', $limit, PDO::PARAM_INT);
        $stmt->bindValue(':offset', $offset, PDO::PARAM_INT);
        $stmt->execute();
        
        $knowledge = $stmt->fetchAll(PDO::FETCH_ASSOC);
        
        echo json_encode([
            'success' => true,
            'data' => $knowledge,
            'total' => $total,
            'page' => $page,
            'limit' => $limit,
            'total_pages' => ceil($total / $limit)
        ]);
        
    } catch (PDOException $e) {
        echo json_encode(['success' => false, 'message' => 'خطا در دریافت اطلاعات: ' . $e->getMessage()]);
    }
    exit;
}

if ($action === 'get_knowledge_categories') {
    try {
        $stmt = $db->prepare("SELECT DISTINCT category FROM knowledge WHERE status = 'approved' ORDER BY category");
        $stmt->execute();
        $categories = $stmt->fetchAll(PDO::FETCH_COLUMN);
        
        $defaultCategories = ['عمومی', 'آموزشی', 'فنی', 'قوانین', 'اخبار', 'بیمه', 'خرید و فروش', 'تعمیرات', 'ایمنی', 'تکنولوژی'];
        $allCategories = array_unique(array_merge($defaultCategories, $categories));
        sort($allCategories);
        
        echo json_encode(['success' => true, 'data' => $allCategories]);
    } catch (Exception $e) {
        $defaultCategories = ['عمومی', 'آموزشی', 'فنی', 'قوانین', 'اخبار', 'بیمه', 'خرید و فروش', 'تعمیرات', 'ایمنی', 'تکنولوژی'];
        echo json_encode(['success' => true, 'data' => $defaultCategories]);
    }
    exit;
}

if ($action === 'save_knowledge') {
    $jsonData = file_get_contents('php://input');
    $data = json_decode($jsonData, true);
    
    if (!$data) {
        echo json_encode(['success' => false, 'message' => 'داده‌های ارسالی نامعتبر است']);
        exit;
    }

    $knowledgeId = isset($data['id']) ? intval($data['id']) : 0;
    $title = trim($data['title'] ?? '');
    $content = trim($data['content'] ?? '');
    $category = trim($data['category'] ?? 'عمومی');
    $tags = trim($data['tags'] ?? '');
    $imageUrl = trim($data['image_url'] ?? '');
    $userDisplayName = trim($data['user_display_name'] ?? '');
    $hideName = isset($data['hide_name']) ? intval($data['hide_name']) : 0;

    if (empty($title)) {
        echo json_encode(['success' => false, 'message' => 'لطفاً عنوان دانستنی را وارد کنید']);
        exit;
    }
    if (empty($content)) {
        echo json_encode(['success' => false, 'message' => 'لطفاً متن دانستنی را وارد کنید']);
        exit;
    }

    $now = date('Y-m-d H:i:s');
    $userName = $currentUser ?? 'کاربر';
    
    if (!empty($userDisplayName) && $hideName == 0) {
        $displayName = $userDisplayName;
    } else if ($hideName == 1) {
        $displayName = 'کاربر ناشناس';
    } else {
        $displayName = $userName;
    }

    try {
        if ($knowledgeId > 0) {
            $stmt = $db->prepare("UPDATE knowledge SET 
                title = :title, 
                content = :content, 
                category = :category, 
                tags = :tags, 
                image_url = :image_url,
                user_display_name = :user_display_name,
                hide_name = :hide_name,
                updated_at = :updated_at,
                status = :status
                WHERE id = :id AND user_id = :user_id");
                
            $stmt->execute([
                ':title' => $title,
                ':content' => $content,
                ':category' => $category,
                ':tags' => $tags,
                ':image_url' => $imageUrl,
                ':user_display_name' => $displayName,
                ':hide_name' => $hideName,
                ':updated_at' => $now,
                ':status' => $isAdmin ? 'approved' : 'pending',
                ':id' => $knowledgeId,
                ':user_id' => $userId
            ]);
            
            if ($stmt->rowCount() > 0) {
                echo json_encode(['success' => true, 'message' => 'دانستنی با موفقیت ویرایش شد']);
            } else {
                echo json_encode(['success' => false, 'message' => 'خطا در ویرایش یا شما دسترسی ندارید']);
            }
        } else {
            $stmt = $db->prepare("INSERT INTO knowledge (
                user_id, user_name, user_display_name, hide_name, title, content, category, tags, image_url, status, created_at, updated_at
            ) VALUES (
                :user_id, :user_name, :user_display_name, :hide_name, :title, :content, :category, :tags, :image_url, :status, :created_at, :updated_at
            )");
            
            $stmt->execute([
                ':user_id' => $userId,
                ':user_name' => $userName,
                ':user_display_name' => $displayName,
                ':hide_name' => $hideName,
                ':title' => $title,
                ':content' => $content,
                ':category' => $category,
                ':tags' => $tags,
                ':image_url' => $imageUrl,
                ':status' => $isAdmin ? 'approved' : 'pending',
                ':created_at' => $now,
                ':updated_at' => $now
            ]);
            
            $newId = $db->lastInsertId();
            echo json_encode(['success' => true, 'message' => 'دانستنی با موفقیت ثبت شد', 'id' => $newId]);
        }
    } catch (PDOException $e) {
        echo json_encode(['success' => false, 'message' => 'خطا در ذخیره اطلاعات: ' . $e->getMessage()]);
    }
    exit;
}

if ($action === 'update_knowledge_status') {
    if (!$isAdmin) { echo json_encode(['success' => false, 'message' => 'دسترسی غیرمجاز']); exit; }
    $id = intval($_POST['id'] ?? 0);
    $status = ($_POST['status'] ?? '') === 'approved' ? 'approved' : 'pending';
    $stmt = $db->prepare("UPDATE knowledge SET status = :status, updated_at = :updated_at WHERE id = :id");
    $stmt->execute([':status' => $status, ':updated_at' => date('Y-m-d H:i:s'), ':id' => $id]);
    echo json_encode(['success' => $stmt->rowCount() > 0, 'message' => 'وضعیت انتشار به‌روزرسانی شد']);
    exit;
}
// ============================================================
// ✅ تایید دانستنی (فقط ادمین) - قبلاً بود ولی مطمئن شو کار می‌کنه
// ============================================================
if ($action === 'approve_knowledge') {
    if (!$isAdmin) {
        echo json_encode(['success' => false, 'message' => 'دسترسی غیرمجاز']);
        exit;
    }
    
    $id = intval($_POST['id'] ?? 0);
    if ($id <= 0) {
        echo json_encode(['success' => false, 'message' => 'شناسه نامعتبر است']);
        exit;
    }
    
    $stmt = $db->prepare("UPDATE knowledge SET status = 'approved', updated_at = :updated_at WHERE id = :id");
    $stmt->execute([':updated_at' => date('Y-m-d H:i:s'), ':id' => $id]);
    
    if ($stmt->rowCount() > 0) {
        echo json_encode(['success' => true, 'message' => '✅ دانستنی با موفقیت تایید شد']);
    } else {
        echo json_encode(['success' => false, 'message' => 'دانستنی یافت نشد یا قبلاً تایید شده است']);
    }
    exit;
}
if ($action === 'like_knowledge') {
    $jsonData = file_get_contents('php://input');
    $data = json_decode($jsonData, true);
    $id = isset($data['id']) ? intval($data['id']) : 0;
    
    if ($id <= 0) {
        echo json_encode(['success' => false, 'message' => 'شناسه نامعتبر است']);
        exit;
    }
    
    try {
        $stmt = $db->prepare("SELECT id FROM knowledge_likes WHERE knowledge_id = :knowledge_id AND user_id = :user_id");
        $stmt->execute([':knowledge_id' => $id, ':user_id' => $userId]);
        $existing = $stmt->fetch();
        
        if ($existing) {
            $stmt = $db->prepare("DELETE FROM knowledge_likes WHERE knowledge_id = :knowledge_id AND user_id = :user_id");
            $stmt->execute([':knowledge_id' => $id, ':user_id' => $userId]);
            $liked = false;
            $message = 'لایک برداشته شد';
        } else {
            $stmt = $db->prepare("INSERT INTO knowledge_likes (knowledge_id, user_id) VALUES (:knowledge_id, :user_id)");
            $stmt->execute([':knowledge_id' => $id, ':user_id' => $userId]);
            $liked = true;
            $message = 'لایک اضافه شد';
        }
        
        $stmt = $db->prepare("SELECT COUNT(*) as count FROM knowledge_likes WHERE knowledge_id = :knowledge_id");
        $stmt->execute([':knowledge_id' => $id]);
        $likeCount = $stmt->fetch()['count'];
        
        echo json_encode([
            'success' => true,
            'message' => $message,
            'liked' => $liked,
            'like_count' => $likeCount
        ]);
        
    } catch (PDOException $e) {
        echo json_encode(['success' => false, 'message' => 'خطا: ' . $e->getMessage()]);
    }
    exit;
}

if ($action === 'get_knowledge_detail') {
    $id = isset($_GET['id']) ? intval($_GET['id']) : 0;
    
    if ($id <= 0) {
        echo json_encode(['success' => false, 'message' => 'شناسه نامعتبر است']);
        exit;
    }
    
    try {
        $ip = $_SERVER['REMOTE_ADDR'] ?? null;
        if ($userId) {
            $checkStmt = $db->prepare("SELECT id FROM knowledge_views WHERE knowledge_id = :knowledge_id AND user_id = :user_id");
            $checkStmt->execute([':knowledge_id' => $id, ':user_id' => $userId]);
            if (!$checkStmt->fetch()) {
                $stmt = $db->prepare("INSERT INTO knowledge_views (knowledge_id, user_id, ip_address) VALUES (:knowledge_id, :user_id, :ip_address)");
                $stmt->execute([':knowledge_id' => $id, ':user_id' => $userId, ':ip_address' => $ip]);
            }
        }
        
        $stmt = $db->prepare("SELECT k.*, 
                (SELECT COUNT(*) FROM knowledge_likes WHERE knowledge_id = k.id) as like_count,
                (SELECT COUNT(*) FROM knowledge_views WHERE knowledge_id = k.id) as view_count,
                (SELECT COUNT(*) FROM knowledge_likes WHERE knowledge_id = k.id AND user_id = :user_id_param) as user_liked
                FROM knowledge k
                WHERE k.id = :id AND (k.status = 'approved' OR k.user_id = :owner_id OR :is_admin = 1)");
        $stmt->execute([':id' => $id, ':user_id_param' => $userId, ':owner_id' => $userId, ':is_admin' => $isAdmin ? 1 : 0]);
        $knowledge = $stmt->fetch(PDO::FETCH_ASSOC);
        
        if (!$knowledge) {
            echo json_encode(['success' => false, 'message' => 'دانستنی یافت نشد']);
            exit;
        }
        
        echo json_encode(['success' => true, 'data' => $knowledge]);
        
    } catch (PDOException $e) {
        echo json_encode(['success' => false, 'message' => 'خطا در دریافت اطلاعات: ' . $e->getMessage()]);
    }
    exit;
}

if ($action === 'update_administrative_letter') {
    $data = json_decode(file_get_contents('php://input'), true) ?: [];
    $id = intval($data['id'] ?? 0);
    $title = trim((string)($data['title'] ?? ''));
    $body = trim((string)($data['body'] ?? ''));
    if ($id <= 0) { echo json_encode(['success'=>false,'message'=>'شناسه مکاتبه نامعتبر است']); exit; }
    if ($title === '' || $body === '') { echo json_encode(['success'=>false,'message'=>'عنوان و متن نامه الزامی است']); exit; }
    $stmt = $db->prepare("UPDATE administrative_letters SET title=:title, receiver=:receiver, subject=:subject, body=:body, closing=:closing, updated_at=NOW() WHERE id=:id AND user_id=:user_id");
    $stmt->execute([
        ':title' => $title,
        ':receiver' => trim((string)($data['receiver'] ?? '')),
        ':subject' => trim((string)($data['subject'] ?? '')),
        ':body' => $body,
        ':closing' => trim((string)($data['closing'] ?? '')),
        ':id' => $id,
        ':user_id' => $userId,
    ]);
    if ($stmt->rowCount() === 0) {
        $check = $db->prepare("SELECT id FROM administrative_letters WHERE id=:id AND user_id=:user_id");
        $check->execute([':id' => $id, ':user_id' => $userId]);
        if (!$check->fetchColumn()) { echo json_encode(['success'=>false,'message'=>'مکاتبه پیدا نشد یا دسترسی ندارید']); exit; }
    }
    echo json_encode(['success'=>true, 'message'=>'تغییرات مکاتبه با موفقیت ذخیره شد', 'id'=>$id]); exit;
}

if ($action === 'save_administrative_letter') {
    $data = json_decode(file_get_contents('php://input'), true) ?: [];
    $id = intval($data['db_id'] ?? 0);
    if (trim($data['title'] ?? '') === '' || trim($data['body'] ?? '') === '') { echo json_encode(['success'=>false,'message'=>'عنوان و متن نامه الزامی است']); exit; }
    $params = [':user_id'=>$userId, ':letter_id'=>intval($data['id'] ?? 0), ':title'=>trim($data['title']), ':receiver'=>trim($data['receiver'] ?? ''), ':subject'=>trim($data['subject'] ?? ''), ':body'=>trim($data['body']), ':closing'=>trim($data['closing'] ?? '')];
    if ($id > 0) {
        $params[':id'] = $id;
        $stmt = $db->prepare("UPDATE administrative_letters SET title=:title, receiver=:receiver, subject=:subject, body=:body, closing=:closing, updated_at=NOW() WHERE id=:id AND user_id=:user_id");
    } else {
        $stmt = $db->prepare("INSERT INTO administrative_letters (user_id, letter_id, title, receiver, subject, body, closing, created_at, updated_at) VALUES (:user_id,:letter_id,:title,:receiver,:subject,:body,:closing,NOW(),NOW())");
    }
    $stmt->execute($params);
    echo json_encode(['success'=>true,'id'=>$id ?: $db->lastInsertId()]); exit;
}

if ($action === 'get_administrative_letters') {
    $stmt = $db->prepare("SELECT * FROM administrative_letters WHERE user_id=:user_id ORDER BY created_at DESC");
    $stmt->execute([':user_id'=>$userId]); echo json_encode(['success'=>true,'data'=>$stmt->fetchAll(PDO::FETCH_ASSOC)]); exit;
}

if ($action === 'delete_administrative_letter') {
    $data = json_decode(file_get_contents('php://input'), true) ?: [];
    $stmt = $db->prepare("DELETE FROM administrative_letters WHERE id=:id AND user_id=:user_id");
    $stmt->execute([':id'=>intval($data['id'] ?? 0), ':user_id'=>$userId]); echo json_encode(['success'=>$stmt->rowCount()>0]); exit;
}

if ($action === 'updateCarVisibility') {
    echo json_encode([
        'success' => false,
        'message' => 'امکان عمومی‌کردن اطلاعات شخصی وجود ندارد.'
    ]);
    exit;
}

echo json_encode(['success' => false, 'message' => 'اکشن نامعتبر']);
exit;
?>
