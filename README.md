# esalat_car

A new Flutter project.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.

https://github.com/Lucifer-ir/esalat_app-main/raw/refs/heads/main/outputs/VOKABIT-universal-release.apk






<?php
require_once 'config.php';
header('Content-Type: application/json');

 $publicActions = ['login'];
if (!in_array($_REQUEST['action'] ?? '', $publicActions) && !isLoggedIn()) {
    echo json_encode(['success' => false, 'message' => 'لطفاً ابتدا وارد شوید']);
    exit;
}

 $action = $_REQUEST['action'] ?? '';
 $db = getDB();
 $isAdmin = isAdmin();
 $currentUser = $_SESSION['username'];
 $userId = $_SESSION['user_id'];
 $isSuperAdmin = ($currentUser === 'admin');

if ($action === 'login') {
    $username = $_POST['username'] ?? '';
    $password = $_POST['password'] ?? '';
    
    $stmt = $db->prepare("SELECT id, username, password_hash, role, is_active, subscription_expiry_date FROM users WHERE username = :username");
    $stmt->execute([':username' => $username]);
    $user = $stmt->fetch();
    
    if ($user && password_verify($password, $user['password_hash'])) {
        if ($user['is_active'] == 1) {
            if ($user['role'] === 'admin') {
                $_SESSION['user_id'] = $user['id'];
                $_SESSION['username'] = $user['username'];
                $_SESSION['role'] = $user['role'];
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
                
                if ($remainingDays > 0) {
                    $_SESSION['user_id'] = $user['id'];
                    $_SESSION['username'] = $user['username'];
                    $_SESSION['role'] = 'user';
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
        if (!$isAdmin) {
            $sql .= " AND (created_by = :user_id OR is_seed = 1)";
            $params[':user_id'] = $userId;
        }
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
    if (!$isAdmin) {
        $sql .= " AND (created_by = $userId OR is_seed = 1)";
    }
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
            'name' => 'سایر گروه‌ها',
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
    
    $groups[] = [
        'name' => 'ثبت تصاویر',
        'icon' => 'camera',
        'count' => 0
    ];
    
    $groups[] = [
        'name' => 'مستندات تصویری',
        'icon' => 'images',
        'count' => $galleryCount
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
    
    if (!$isAdmin) {
        $sql .= " AND (v.created_by = ? OR v.is_seed = 1)";
        $params[] = $userId;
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
    $sql = "SELECT vm.*, u.username as created_by_username 
            FROM vehicle_media vm 
            LEFT JOIN users u ON vm.created_by = u.id 
            WHERE 1=1";
    
    if (!$isAdmin) {
        $sql .= " AND (vm.created_by = :user_id OR (SELECT role FROM users WHERE vm.created_by = users.id) = 'admin')";
        $stmt = $db->prepare($sql);
        $stmt->execute([':user_id' => $userId]);
    } else {
        $stmt = $db->prepare($sql);
        $stmt->execute();
    }
    
    $images = $stmt->fetchAll();
    echo json_encode(['success' => true, 'data' => $images]);
    exit;
}

if ($action === 'uploadImage') {
    $vehicleName = $_POST['vehicle_name'] ?? '';
    $description = $_POST['description'] ?? '';
    
    if (empty($vehicleName) || !isset($_FILES['image']) || $_FILES['image']['error'] !== UPLOAD_ERR_OK) {
        echo json_encode(['success' => false, 'message' => 'لطفاً نام خودرو و تصویر را انتخاب کنید']);
        exit;
    }
    
    $allowedTypes = ['image/jpeg', 'image/png', 'image/gif', 'image/webp', 'image/jpg'];
    if (!in_array($_FILES['image']['type'], $allowedTypes)) {
        echo json_encode(['success' => false, 'message' => 'فرمت فایل مجاز نیست. فقط JPEG، PNG، GIF، WEBP مجاز است']);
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
    
    $ext = pathinfo($_FILES['image']['name'], PATHINFO_EXTENSION);
    $filename = date('Ymd_His') . '_' . uniqid() . '.' . $ext;
    $uploadFile = VEHICLE_MEDIA_DIR . $filename;
    $webPath = '/uploads/vehicle_media/' . $filename;
    
    if (move_uploaded_file($_FILES['image']['tmp_name'], $uploadFile)) {
        $stmt = $db->prepare("INSERT INTO vehicle_media (vehicle_name, description, file_path, original_name, mime_type, file_size, created_by, created_at) VALUES (:vehicle_name, :description, :file_path, :original_name, :mime_type, :file_size, :created_by, :created_at)");
        $stmt->execute([
            ':vehicle_name' => $vehicleName,
            ':description' => $description,
            ':file_path' => $webPath,
            ':original_name' => $_FILES['image']['name'],
            ':mime_type' => $_FILES['image']['type'],
            ':file_size' => $_FILES['image']['size'],
            ':created_by' => $userId,
            ':created_at' => date('Y-m-d H:i:s')
        ]);
        echo json_encode(['success' => true, 'message' => 'تصویر با موفقیت آپلود شد']);
    } else {
        echo json_encode(['success' => false, 'message' => 'خطا در آپلود تصویر']);
    }
    exit;
}

if ($action === 'deleteImage') {
    $id = $_POST['id'] ?? 0;
    
    $stmt = $db->prepare("SELECT file_path FROM vehicle_media WHERE id = :id");
    $stmt->execute([':id' => $id]);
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
    
    $amount = getSetting('monthly_subscription_price', '399000');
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
    $expiryDate = ($role === 'admin') ? null : date('Y-m-d', strtotime('+30 days'));
    $remainingDays = ($role === 'admin') ? -1 : 30;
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
    
    $monthly = $_POST['monthly'] ?? 399000;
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
    // اضافه کردن کلید کارت و صاحب کارت به لیست خواندن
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
    
    // اگر کاربر ادمین نیست، فقط خودروهای خودش و پایه را ببینید
    if (!$isAdmin) {
        $sql .= " AND (created_by = $userId OR is_seed = 1)";
    }
    
    $stmt = $db->prepare($sql);
    $stmt->execute();
    $cars = $stmt->fetchAll();
    
    echo json_encode(['success' => true, 'data' => $cars]);
    exit;
}
echo json_encode(['success' => false, 'message' => 'اکشن نامعتبر']);
exit;
?>