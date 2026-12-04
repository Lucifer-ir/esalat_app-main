<?php
require_once 'config.php';

if (!isLoggedIn()) {
    header('Location: index.php');
    exit;
}

$isAdmin = isAdmin();
$currentUser = $_SESSION['username'];
$userId = $_SESSION['user_id'];
$isSuperAdmin = ($currentUser === 'admin');

$primaryColor = getSetting('primary_color', '#6d28d9');
$sidebarBgColor = getSetting('sidebar_bg_color', '#6d28d9');
$sidebarTextColor = getSetting('sidebar_text_color', '#ffffff');
$cardBgColor = getSetting('card_bg_color', '#ffffff');
$cardTextColor = getSetting('card_text_color', '#111827');
$iconColor = getSetting('icon_color', '#6d28d9');
$cardIconColor = getSetting('card_icon_color', '#6d28d9');
$fontSizeBase = getSetting('font_size_base', '16');
$bodyBgColor = getSetting('body_bg_color', '#f9fafb');
$monthlyPrice = getSetting('monthly_subscription_price', '50000');
$appPrice = getSetting('app_purchase_price', '299000');
$aboutText = getSetting('about_us_text', 'اپلیکیشن اصالت خودرو\nنسخه 2.0\nwww.esalatcar.ir');
$cardNumber = getSetting('card_number', '6037-9975-1234-5678');
$cardOwner = getSetting('card_owner_name', 'نام صاحب کارت');
$introVideoUrl = getSetting('intro_video_url', '');
$demoVideoBase64 = getSetting('demo_video_base64', '');
$demoVideoPath = getSetting('demo_video_path', '');  
$gridColsMobile = getSetting('grid_cols_mobile', '2');
$gridColsTablet = getSetting('grid_cols_tablet', '3');
$gridColsDesktop = getSetting('grid_cols_desktop', '6');

$userRemainingDays = -1;
$userStatus = 'نامحدود';
if (!$isAdmin) {
    $db = getDB();
    $stmt = $db->prepare("SELECT subscription_expiry_date FROM users WHERE id = :id");
    $stmt->execute([':id' => $userId]);
    $user = $stmt->fetch();
    if ($user && $user['subscription_expiry_date']) {
        $now = new DateTime();
        $now->setTime(0, 0, 0);
        $expiry = new DateTime($user['subscription_expiry_date']);
        $expiry->setTime(0, 0, 0);
        $userRemainingDays = $now <= $expiry ? $now->diff($expiry)->days : 0;
        if ($userRemainingDays > 0) {
            $userStatus = $userRemainingDays . ' روز';
        } elseif ($userRemainingDays == 0) {
            $userStatus = 'منقضی';
        } else {
            $userStatus = 'نامحدود';
        }
    } else {
        $userRemainingDays = -1;
        $userStatus = 'نامحدود';
    }
}
?>
<!DOCTYPE html>
<html lang="fa" dir="rtl">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0, user-scalable=no">
    <title>اصالت خودرو | پنل مدیریت حرفه‌ای</title>
    <link rel="preconnect" href="https://cdnjs.cloudflare.com">
    <link rel="stylesheet" href="https://cdnjs.cloudflare.com/ajax/libs/font-awesome/6.0.0-beta3/css/all.min.css">
    <link rel="stylesheet" href="style.css">
    <script src="https://cdnjs.cloudflare.com/ajax/libs/jquery/3.7.1/jquery.min.js"></script>
    <style>
        @font-face {
            font-family: 'VazirCustom';
            font-style: normal;
            font-weight: 400;
            src: url('400.woff2') format('woff2');
            font-display: swap;
        }
        
        * { margin: 0; padding: 0; box-sizing: border-box; user-select: none; -webkit-user-select: none; }
        body { font-family: 'VazirCustom', 'Inter', system-ui, sans-serif; transition: all 0.2s ease; background-color: #8f8f8f; font-size: <?php echo $fontSizeBase; ?>px; }
        #cart-home-all{background-color: <?php echo $bodyBgColor; ?>;border-radius: 15px;}
        @media(max-width:750px)#cart-home-all{border-radius: 90px;padding-top: 50px;padding-bottom: 50px;} 
        input, textarea { user-select: text; -webkit-user-select: text; }
        
        ::-webkit-scrollbar { width: 6px; height: 6px; }
        ::-webkit-scrollbar-track { background: #f1f1f1; border-radius: 10px; }
        ::-webkit-scrollbar-thumb { background: <?php echo $primaryColor; ?>; border-radius: 10px; }
        
        .sidebar-scroll {
            height: calc(100vh - 350px);
            overflow-y: auto;
            overflow-x: hidden;
            padding-left: 4px;
        }
        .sidebar-scroll::-webkit-scrollbar { width: 4px; }
        .sidebar-scroll::-webkit-scrollbar-track { background: rgba(255,255,255,0.1); border-radius: 10px; }
        .sidebar-scroll::-webkit-scrollbar-thumb { background: rgba(255,255,255,0.3); border-radius: 10px; }
        
        .modal-transition { transition: opacity 0.2s ease, visibility 0.2s ease; }
        .sidebar-transition { transition: transform 0.3s cubic-bezier(0.4, 0, 0.2, 1); }
        .card-hover { transition: all 0.2s ease; }
        .card-hover:hover { transform: translateY(-2px); box-shadow: 0 8px 20px rgba(0,0,0,0.1); }
        
        input, select, textarea { transition: all 0.15s ease; font-family: inherit; border-radius: 16px !important; }
        input:focus, select:focus, textarea:focus { outline: none; border-color: <?php echo $primaryColor; ?>; box-shadow: 0 0 0 2px rgba(109,40,217,0.1); }
        
        .settings-tab-custom { transition: all 0.2s ease; border-radius: 12px; }
        .settings-tab-custom.active { background-color: <?php echo $primaryColor; ?> !important; color: white !important; }
        
        .grid-responsive {
            display: grid;
            gap: 1rem;
        }
        @media (max-width: 640px) { .grid-responsive { grid-template-columns: repeat(<?php echo $gridColsMobile; ?>, minmax(0, 1fr)); } }
        @media (min-width: 641px) and (max-width: 768px) { .grid-responsive { grid-template-columns: repeat(<?php echo $gridColsTablet; ?>, minmax(0, 1fr)); } }
        @media (min-width: 769px) { .grid-responsive { grid-template-columns: repeat(<?php echo $gridColsDesktop; ?>, minmax(0, 1fr)); } }
        
        .group-card {
            position: relative;
            transition: all 0.2s ease;
        }
        .group-card:hover {
            transform: translateY(-3px);
            box-shadow: 0 10px 25px -5px rgba(0,0,0,0.1);
        }
        .group-badge {
            position: absolute;
            top: 8px;
            left: 8px;
            background-color: <?php echo $primaryColor; ?>;
            color: white;
            font-size: 10px;
            font-weight: bold;
            padding: 2px 8px;
            border-radius: 20px;
            min-width: 24px;
            text-align: center;
        }
        
        .color-preset { transition: all 0.2s ease; border-radius: 50%; cursor: pointer; }
        .color-preset:hover { transform: scale(1.05); box-shadow: 0 4px 12px rgba(0,0,0,0.2); }
        
        .footer-copyright {
            text-align: center;
            padding: 1rem;
            font-size: 0.75rem;
            border-top: 1px solid rgba(255,255,255,0.2);
            margin-top: 1rem;
            color: #d8b4fe;
        }
        .footer-copyright a { color: #f0abfc; text-decoration: none; font-weight: 500; }
        
        .file-upload-wrapper {
            position: relative;
            display: inline-block;
            width: 100%;
        }
        .file-upload-wrapper input[type="file"] {
            position: absolute;
            opacity: 0;
            width: 100%;
            height: 100%;
            cursor: pointer;
        }
        .file-upload-label {
            display: flex;
            align-items: center;
            justify-content: center;
            gap: 8px;
            padding: 10px 16px;
            background-color: #f3f4f6;
            border: 1px solid #e5e7eb;
            border-radius: 16px;
            color: #374151;
            cursor: pointer;
            transition: all 0.2s;
        }
        .file-upload-label:hover { background-color: #e5e7eb; }
        
        .sidebar-item {
            background-color: rgba(255,255,255,0.1);
            border-radius: 12px;
            margin-bottom: 6px;
            transition: all 0.2s;
            box-shadow: 0 1px 2px rgba(0,0,0,0.05);
        }
        .sidebar-item:hover { background-color: rgba(255,255,255,0.1); transform: translateX(-3px); }
        .sidebar-item i { color: <?php echo $iconColor; ?> !important; }
        .sidebar-item span { color: <?php echo $sidebarTextColor; ?> !important; }
        
        .sidebar-item-mobile {
            background-color: rgba(255,255,255,0.1);
            border-radius: 12px;
            margin-bottom: 6px;
            transition: all 0.2s;
        }
        .sidebar-item-mobile:hover { background-color: rgba(255,255,255,0.2); transform: translateX(-3px); }
        .sidebar-item-mobile i { color: <?php echo $iconColor; ?> !important; }
        .sidebar-item-mobile span { color: <?php echo $sidebarTextColor; ?> !important; }
        
        .dynamic-sidebar-badge span, .dynamic-sidebar-badge p, .dynamic-sidebar-badge div { color: <?php echo $sidebarTextColor; ?> !important; }
        
        .form-input-custom {
            border-radius: 20px !important;
            padding: 12px 16px !important;
            background-color: #f9fafb;
            border: 1px solid #e5e7eb;
        }
        .form-input-custom:focus { border-color: <?php echo $primaryColor; ?>; background-color: white; }
        
        .form-label {
            display: block;
            font-size: 0.875rem;
            font-weight: 500;
            color: #374151;
            margin-bottom: 0.5rem;
        }
        
        .badge-alert {
            background-color: #ef4444;
            color: white;
            border-radius: 20px;
            padding: 2px 10px;
            font-size: 11px;
            margin-right: auto;
        }
        
        .car-detail-table {
            background-color: #1e1e2e;
            border-radius: 16px;
            padding: 12px;
            margin-top: 8px;
            width: 100%;
            font-size: 15px;
        }
        .car-detail-table td {
            padding: 6px 8px;
            border-bottom: 1px solid #334155;
            color: #e2e8f0;
        }
        .car-detail-table tr:last-child td { border-bottom: none; }
        .car-detail-table td:first-child { font-weight: 600; width: 35%; color: #a5b4fc; }
        
        .modal { z-index: 1000; }
        .modal-overlay { z-index: 999; }
        
        .bg-primary { background-color: <?php echo $primaryColor; ?> !important; }
        .text-primary { color: <?php echo $primaryColor; ?> !important; }
        .dynamic-sidebar { background-color: <?php echo $sidebarBgColor; ?> !important; }
        
        .toast-notify {
            position: fixed;
            bottom: 20px;
            right: 20px;
            background: #333;
            color: white;
            padding: 12px 24px;
            border-radius: 12px;
            z-index: 2000;
            transform: translateX(400px);
            transition: transform 0.3s ease;
        }
        .toast-notify.show { transform: translateX(0); }
        
        .receipt-item { transition: all 0.3s ease; }
        .receipt-item.removing { opacity: 0; transform: translateX(-20px); }
        
        .search-input { transition: all 0.2s ease; }
        .search-input:focus { border-color: <?php echo $primaryColor; ?> !important; box-shadow: 0 0 0 2px rgba(109,40,217,0.1) !important; }

        /* استایل مودال دانستنی‌ها */
        .knowledge-item {
            transition: all 0.2s ease;
        }
        .knowledge-item:hover {
            border-color: <?php echo $primaryColor; ?> !important;
        }
        .line-clamp-2 {
            display: -webkit-box;
            -webkit-line-clamp: 2;
            -webkit-box-orient: vertical;
            overflow: hidden;
        }
    </style>
</head>
<body>

<div id="mainApp" class="min-h-screen">
    <header class="sticky top-0 z-40 border-b lg:hidden" style="background-color: <?php echo getSetting('header_bg_color', '#ffffff'); ?>; border-color: #e5e7eb;">
        <div class="px-4 py-3 flex justify-between items-center" style="background-color: #012b4b;padding-top: 1.5rem;padding-bottom: 1.5rem;">
            <button id="menuBtn" class="w-10 h-10 rounded-full transition flex items-center justify-center" style="background-color: #f3f4f6;"><i class="fas fa-bars" style="color: <?php echo $primaryColor; ?>;"></i></button>
            <div class="flex items-center gap-2 px-3 py-1.5 rounded-full" style="background-color: #f0e9fb;">
                <i class="fas fa-calendar-alt text-xs" style="color: <?php echo $primaryColor; ?>;"></i>
                <span class="text-xs font-medium text-gray-700">اشتراک سه ماهه</span>
                <span id="costDisplayMobile" class="text-xs font-bold" style="color: <?php echo $primaryColor; ?>;"><?php echo number_format($monthlyPrice); ?> تومان</span>
            </div>
        </div>
    </header>

    <div class="flex">
        <aside id="desktopSidebar" class="hidden lg:block w-72 min-h-screen fixed right-0 top-0 overflow-y-auto dynamic-sidebar" style="background-color: <?php echo $sidebarBgColor; ?>;">
            <div class="p-5">
                <div class="flex items-center gap-3 mb-8">
                    <div class="w-10 h-10 rounded-xl flex items-center justify-center bg-white/20"><i class="fas fa-car text-white text-lg"></i></div>
                    <div><h2 class="font-bold text-white">اصالت خودرو</h2><p class="text-xs text-purple-200">پنل مدیریت</p></div>
                </div>
                
                <div class="rounded-xl p-4 mb-6 dynamic-sidebar-badge" style="background-color: rgba(255,255,255,0.1);">
                    <div class="flex items-center gap-3 mb-3">
                        <div class="w-12 h-12 bg-white/20 rounded-full flex items-center justify-center"><i class="fas fa-user-circle text-2xl text-white"></i></div>
                        <div><p id="userNameDisplay" class="font-semibold text-sm text-white"><?php echo htmlspecialchars($_SESSION['username']); ?></p><p id="userMobileDisplay" class="text-xs text-purple-200"><?php echo htmlspecialchars($currentUser); ?></p></div>
                    </div>
                    <div class="border-t border-white/20 pt-3">
                        <div class="flex justify-between items-center mb-2"><span class="text-xs text-purple-200">وضعیت اشتراک</span><span id="subscriptionStatus" class="text-xs font-bold text-green-300"><?php echo $isAdmin ? 'ادمین' : ($userRemainingDays > 0 ? 'فعال' : ($userRemainingDays == -1 ? 'نامحدود' : 'منقضی')); ?></span></div>
                        <div class="flex justify-between items-center"><span class="text-xs text-purple-200">زمان باقی‌مانده</span><span id="subscriptionRemaining" class="text-sm font-bold text-white"><?php echo $isAdmin ? 'ادمین' : ($userRemainingDays > 0 ? $userRemainingDays . ' روز' : ($userRemainingDays == -1 ? 'نامحدود' : 'منقضی')); ?></span></div>
                        <div class="flex justify-between items-center mt-3 pt-2 border-t border-white/20"><span class="text-xs text-purple-200">قیمت خرید اپلیکیشن</span><span id="appPurchasePrice" class="text-sm font-bold text-white"><?php echo number_format($appPrice); ?> تومان</span></div>
                        <div class="flex justify-between items-center mt-2"><span class="text-xs text-purple-200">قیمت اشتراک سه ماهه</span><span id="sidebarMonthlyPrice" class="text-sm font-bold text-white"><?php echo number_format($monthlyPrice * 3); ?> تومان</span></div>
                    </div>
                </div>
                
                <div class="sidebar-scroll">
                    <nav class="space-y-2">
                        <button class="sidebar-item w-full text-right px-3 py-2.5 transition flex items-center gap-3 text-sm" data-action="dashboard"><i class="fas fa-chart-line w-5"></i><span>داشبورد</span></button>
                        <?php if (!$isAdmin): ?>
                        <button class="sidebar-item w-full text-right px-3 py-2.5 transition flex items-center gap-3 text-sm" data-action="sendReceipt"><i class="fas fa-upload w-5"></i><span>ارسال رسید اشتراک</span></button>
                        <?php endif; ?>
                        <?php if ($isAdmin): ?>
                        <button class="sidebar-item w-full text-right px-3 py-2.5 transition flex items-center gap-3 text-sm" data-action="manageUsers"><i class="fas fa-users w-5"></i><span>مدیریت کاربران</span></button>
                        <a href="inquiries-pricing.php" class="sidebar-item w-full text-right px-3 py-2.5 transition flex items-center gap-3 text-sm" style="text-decoration:none;color:inherit"><i class="fas fa-file-invoice-dollar w-5"></i><span>قیمت استعلام‌ها و مبایعه‌نامه</span></a>
                        <button class="sidebar-item w-full text-right px-3 py-2.5 transition flex items-center gap-3 text-sm" data-action="editSubs"><i class="fas fa-edit w-5"></i><span>تغییر قیمت‌ها</span></button>
                        <button class="sidebar-item w-full text-right px-3 py-2.5 transition flex items-center gap-3 text-sm" data-action="receipts"><i class="fas fa-receipt w-5"></i><span>رسیدهای کاربران</span><span id="receiptsBadge" class="badge-alert hidden">جدید</span></button>
                        <button class="sidebar-item w-full text-right px-3 py-2.5 transition flex items-center gap-3 text-sm" data-action="walletCharges"><i class="fas fa-wallet w-5"></i><span>شارژ کیف پول</span><span id="walletChargesBadge" class="badge-alert hidden">جدید</span></button>
                        <button class="sidebar-item w-full text-right px-3 py-2.5 transition flex items-center gap-3 text-sm" data-action="backup"><i class="fas fa-database w-5"></i><span>پشتیبان‌گیری</span></button>
                        <button class="sidebar-item w-full text-right px-3 py-2.5 transition flex items-center gap-3 text-sm" data-action="customSettings"><i class="fas fa-cog w-5"></i><span>تنظیمات سفارشی</span></button>
                        <button class="sidebar-item w-full text-right px-3 py-2.5 transition flex items-center gap-3 text-sm" data-action="manageTickets"><i class="fas fa-headset w-5"></i><span>مدیریت تیکت‌ها</span></button>
                        <!-- ============================================================ -->
                        <!-- دکمه مدیریت دانستنی‌ها (فقط برای ادمین) -->
                        <!-- ============================================================ -->
                        <button class="sidebar-item w-full text-right px-3 py-2.5 transition flex items-center gap-3 text-sm" data-action="manageKnowledge"><i class="fas fa-lightbulb w-5"></i><span>مدیریت دانستنی‌ها</span></button>
                        <!-- ============================================================ -->
                        <button class="sidebar-item w-full text-right px-3 py-2.5 transition flex items-center gap-3 text-sm" data-action="manageAdmins"><i class="fas fa-user-shield w-5"></i><span>مدیریت ادمین‌ها</span></button>
                        <?php endif; ?>
                        <?php if (!$isAdmin): ?>
                        <button class="sidebar-item w-full text-right px-3 py-2.5 transition flex items-center gap-3 text-sm" data-action="tickets"><i class="fas fa-ticket-alt w-5"></i><span>تیکت‌های من</span></button>
                        <button class="sidebar-item w-full text-right px-3 py-2.5 transition flex items-center gap-3 text-sm" data-action="changePass"><i class="fas fa-key w-5"></i><span>تغییر رمز عبور</span></button>
                        <?php endif; ?>
                        <button class="sidebar-item w-full text-right px-3 py-2.5 transition flex items-center gap-3 text-sm" data-action="support"><i class="fas fa-headset w-5"></i><span>پشتیبانی</span></button>
                        <button class="sidebar-item w-full text-right px-3 py-2.5 transition flex items-center gap-3 text-sm" data-action="about"><i class="fas fa-info-circle w-5"></i><span>درباره ما</span></button>
                        <button class="sidebar-item w-full text-right px-3 py-2.5 transition flex items-center gap-3 text-sm text-red-600" data-action="logout"><i class="fas fa-sign-out-alt w-5"></i><span>خروج</span></button>
                    </nav>
                </div>
                
                <div class="footer-copyright">
                    <span>طراحی توسط </span><a href="https://websera.ir" target="_blank">وب سرا</a>
                </div>
            </div>
        </aside>
        
        <div id="mobileSidebar" class="fixed top-0 right-0 w-80 h-full shadow-2xl sidebar-transition transform translate-x-full z-50 lg:hidden overflow-y-auto dynamic-sidebar" style="background-color: <?php echo $sidebarBgColor; ?>;">
            <div class="p-5">
                <div class="flex justify-between items-center mb-6">
                    <div class="flex items-center gap-2"><div class="w-8 h-8 rounded-lg flex items-center justify-center bg-white/20"><i class="fas fa-car text-white text-sm"></i></div><span class="font-bold text-white text-sm">اصالت خودرو</span></div>
                    <button id="closeSidebar" class="w-8 h-8 rounded-full transition bg-white/20 text-white"><i class="fas fa-times text-sm"></i></button>
                </div>
                
                <div class="rounded-xl p-4 mb-6 dynamic-sidebar-badge" style="background-color: rgba(255,255,255,0.1);">
                    <div class="flex items-center gap-3 mb-3">
                        <div class="w-12 h-12 bg-white/20 rounded-full flex items-center justify-center"><i class="fas fa-user-circle text-2xl text-white"></i></div>
                        <div><p id="mobileUserNameDisplay" class="font-semibold text-sm text-white"><?php echo htmlspecialchars($_SESSION['username']); ?></p><p id="mobileUserMobileDisplay" class="text-xs text-purple-200"><?php echo htmlspecialchars($currentUser); ?></p></div>
                    </div>
                    <div class="border-t border-white/20 pt-3">
                        <div class="flex justify-between items-center mb-2"><span class="text-xs text-purple-200">وضعیت اشتراک</span><span id="mobileSubscriptionStatus" class="text-xs font-bold text-green-300"><?php echo $isAdmin ? 'ادمین' : ($userRemainingDays > 0 ? 'فعال' : ($userRemainingDays == -1 ? 'نامحدود' : 'منقضی')); ?></span></div>
                        <div class="flex justify-between items-center"><span class="text-xs text-purple-200">زمان باقی‌مانده</span><span id="mobileSubscriptionRemaining" class="text-xs font-bold text-white"><?php echo $isAdmin ? 'ادمین' : ($userRemainingDays > 0 ? $userRemainingDays . ' روز' : ($userRemainingDays == -1 ? 'نامحدود' : 'منقضی')); ?></span></div>
                        <div class="flex justify-between items-center mt-3 pt-2 border-t border-white/20"><span class="text-xs text-purple-200">قیمت خرید اپلیکیشن</span><span id="mobileAppPurchasePrice" class="text-xs font-bold text-white"><?php echo number_format($appPrice); ?> تومان</span></div>
                        <div class="flex justify-between items-center mt-2"><span class="text-xs text-purple-200">قیمت اشتراک سه ماهه</span><span id="mobileSidebarMonthlyPrice" class="text-xs font-bold text-white"><?php echo number_format($monthlyPrice * 3); ?> تومان</span></div>
                    </div>
                </div>
                
                <div class="sidebar-scroll">
                    <nav class="space-y-2">
                        <button class="sidebar-item-mobile w-full text-right px-3 py-2.5 rounded-xl transition flex items-center gap-3 text-sm" data-action="dashboard"><i class="fas fa-chart-line w-5"></i><span>داشبورد</span></button>
                        <?php if (!$isAdmin): ?>
                        <button class="sidebar-item-mobile w-full text-right px-3 py-2.5 rounded-xl transition flex items-center gap-3 text-sm" data-action="sendReceipt"><i class="fas fa-upload w-5"></i><span>ارسال رسید</span></button>
                        <?php endif; ?>
                        <?php if ($isAdmin): ?>
                        <button class="sidebar-item-mobile w-full text-right px-3 py-2.5 rounded-xl transition flex items-center gap-3 text-sm" data-action="manageUsers"><i class="fas fa-users w-5"></i><span>مدیریت کاربران</span></button>
                        <button class="sidebar-item-mobile w-full text-right px-3 py-2.5 rounded-xl transition flex items-center gap-3 text-sm" data-action="editSubs"><i class="fas fa-edit w-5"></i><span>تغییر قیمت‌ها</span></button>
                        <button class="sidebar-item-mobile w-full text-right px-3 py-2.5 rounded-xl transition flex items-center gap-3 text-sm" data-action="receipts"><i class="fas fa-receipt w-5"></i><span>رسیدها</span><span id="mobileReceiptsBadge" class="badge-alert hidden">جدید</span></button>
                        <button class="sidebar-item-mobile w-full text-right px-3 py-2.5 rounded-xl transition flex items-center gap-3 text-sm" data-action="walletCharges"><i class="fas fa-wallet w-5"></i><span>شارژ کیف پول</span></button>
                        <button class="sidebar-item-mobile w-full text-right px-3 py-2.5 rounded-xl transition flex items-center gap-3 text-sm" data-action="backup"><i class="fas fa-database w-5"></i><span>پشتیبان</span></button>
                        <button class="sidebar-item-mobile w-full text-right px-3 py-2.5 rounded-xl transition flex items-center gap-3 text-sm" data-action="customSettings"><i class="fas fa-cog w-5"></i><span>تنظیمات</span></button>
                        <button class="sidebar-item-mobile w-full text-right px-3 py-2.5 rounded-xl transition flex items-center gap-3 text-sm" data-action="manageTickets"><i class="fas fa-headset w-5"></i><span>مدیریت تیکت</span></button>
                        <!-- ============================================================ -->
                        <!-- دکمه مدیریت دانستنی‌ها (فقط برای ادمین) -->
                        <!-- ============================================================ -->
                        <button class="sidebar-item-mobile w-full text-right px-3 py-2.5 rounded-xl transition flex items-center gap-3 text-sm" data-action="manageKnowledge"><i class="fas fa-lightbulb w-5"></i><span>مدیریت دانستنی‌ها</span></button>
                        <!-- ============================================================ -->
                        <button class="sidebar-item-mobile w-full text-right px-3 py-2.5 rounded-xl transition flex items-center gap-3 text-sm" data-action="manageAdmins"><i class="fas fa-user-shield w-5"></i><span>مدیریت ادمین</span></button>
                        <?php endif; ?>
                        <?php if (!$isAdmin): ?>
                        <button class="sidebar-item-mobile w-full text-right px-3 py-2.5 rounded-xl transition flex items-center gap-3 text-sm" data-action="tickets"><i class="fas fa-ticket-alt w-5"></i><span>تیکت‌ها</span></button>
                        <button class="sidebar-item-mobile w-full text-right px-3 py-2.5 rounded-xl transition flex items-center gap-3 text-sm" data-action="changePass"><i class="fas fa-key w-5"></i><span>تغییر رمز</span></button>
                        <?php endif; ?>
                        <button class="sidebar-item-mobile w-full text-right px-3 py-2.5 rounded-xl transition flex items-center gap-3 text-sm" data-action="support"><i class="fas fa-headset w-5"></i><span>پشتیبانی</span></button>
                        <button class="sidebar-item-mobile w-full text-right px-3 py-2.5 rounded-xl transition flex items-center gap-3 text-sm" data-action="about"><i class="fas fa-info-circle w-5"></i><span>درباره ما</span></button>
                        <button class="sidebar-item-mobile w-full text-right px-3 py-2.5 rounded-xl transition flex items-center gap-3 text-sm bg-red-500/20 text-red-200" data-action="logout"><i class="fas fa-sign-out-alt w-5"></i><span>خروج</span></button>
                    </nav>
                </div>
            </div>
        </div>
        
        <main class="lg:mr-72 flex-1">
            <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6" id="cart-home-all">
                <div class="hidden lg:flex justify-between items-center mb-6">
                    <div><h1 class="text-xl font-bold text-gray-900">داشبورد مدیریت</h1><p class="text-sm text-gray-500">مدیریت خودروها و تصاویر</p></div>
                    <div class="flex items-center gap-3">
                        <button id="newCarBtn" class="new-car-button inline-flex items-center gap-2 px-4 py-2 text-white text-sm font-medium rounded-xl transition shadow-sm" style="background-color: <?php echo $primaryColor; ?>;"><i class="fas fa-plus text-xs"></i><span>ثبت خودرو جدید</span></button>
                    </div>
                </div>
                <div class="flex justify-end gap-3 mb-5 lg:hidden">
                    <button id="newCarBtnMobile" class="new-car-button inline-flex items-center gap-2 px-4 py-2 text-white text-sm font-medium rounded-xl transition shadow-sm" style="background-color: <?php echo $primaryColor; ?>;"><i class="fas fa-plus text-xs"></i><span>خودرو جدید</span></button>
                </div>
                <div id="groupsGrid" class="grid-responsive mb-8"></div>
            </div>
        </main>
    </div>
</div>

<div id="overlay" class="fixed inset-0 bg-black/50 backdrop-blur-sm z-40 hidden transition-all"></div>
<div id="toastMsg" class="toast-notify"></div>

<!-- مودال ویدئو -->
<div id="videoModal" class="fixed inset-0 z-[2000] flex items-center justify-center hidden transition-all" style="background-color: rgba(0,0,0,0.9);">
    <div class="relative w-full max-w-3xl mx-4">
        <button id="closeVideoModal" class="absolute -top-12 left-0 text-white text-2xl"><i class="fas fa-times"></i></button>
        <video id="introVideoPlayer" class="w-full rounded-xl" controls></video>
    </div>
</div>

<!-- مودال ارسال رسید -->
<div id="sendReceiptModal" class="fixed inset-0 z-[1000] flex items-center justify-center hidden transition-all">
    <div class="rounded-2xl p-6 w-full max-w-md shadow-2xl bg-white border">
        <div class="flex justify-between items-center mb-4"><h3 class="text-xl font-bold">ارسال رسید اشتراک</h3><button class="close-modal-btn w-8 h-8 rounded-full bg-gray-100"><i class="fas fa-times"></i></button></div>
        <div class="space-y-4">
            <div class="p-4 rounded-xl text-center text-white" style="background: <?php echo $primaryColor; ?>;">
                <p class="text-sm opacity-90 mb-1">مبلغ اشتراک سه ماهه</p>
                <p class="text-2xl font-bold" id="monthlyAmountDisplay"><?php echo number_format($monthlyPrice * 3); ?> تومان</p>
                <div class="border-t border-white/20 mt-3 pt-3"><p class="text-xs">شماره کارت:</p><p class="text-lg font-mono"><?php echo $cardNumber; ?></p><p class="text-xs">به نام: <?php echo $cardOwner; ?></p></div>
            </div>
            <div class="file-upload-wrapper"><input type="file" id="receiptImage" accept="image/*"><div class="file-upload-label"><i class="fas fa-image"></i><span>انتخاب تصویر رسید</span></div></div>
            <div id="receiptImagePreview"></div>
            <button id="submitReceiptBtn" class="w-full text-white py-2 rounded-xl" style="background: <?php echo $primaryColor; ?>;">ارسال رسید</button>
        </div>
    </div>
</div>

<!-- مودال تغییر رمز کاربر عادی -->
<div id="changePasswordModal" class="fixed inset-0 z-[1000] flex items-center justify-center hidden">
    <div class="rounded-2xl p-6 w-full max-w-md shadow-2xl bg-white border">
        <div class="flex justify-between items-center mb-4"><h3 class="text-xl font-bold text-gray-900">تغییر رمز عبور</h3><button class="close-modal-btn w-8 h-8 rounded-full bg-gray-100"><i class="fas fa-times"></i></button></div>
        <div class="space-y-4">
            <div><label class="form-label">رمز عبور فعلی</label><input type="password" id="oldPasswordUser" class="w-full px-3 py-2 rounded-xl bg-gray-50 border" placeholder="رمز فعلی را وارد کنید"></div>
            <div><label class="form-label">رمز عبور جدید (۴ رقم)</label><input type="password" id="newPasswordUser" class="w-full px-3 py-2 rounded-xl bg-gray-50 border" placeholder="رمز جدید ۴ رقمی" maxlength="4"></div>
            <div><label class="form-label">تکرار رمز عبور جدید</label><input type="password" id="confirmPasswordUser" class="w-full px-3 py-2 rounded-xl bg-gray-50 border" placeholder="تکرار رمز جدید" maxlength="4"></div>
            <div id="userPassMsg" class="text-xs text-center text-red-500"></div>
            <button id="saveUserPasswordBtn" class="w-full text-white py-2 rounded-xl" style="background: <?php echo $primaryColor; ?>">تغییر رمز عبور</button>
        </div>
    </div>
</div>

<div id="customSettingsModal" class="fixed inset-0 z-[1000] flex items-center justify-center hidden">
    <div class="rounded-2xl p-6 w-full max-w-4xl max-h-[90vh] overflow-y-auto bg-white border">
        <div class="flex justify-between items-center mb-4"><h3 class="text-xl font-bold">تنظیمات سفارشی</h3><button class="close-modal-btn w-8 h-8 rounded-full bg-gray-100"><i class="fas fa-times"></i></button></div>
        <div class="flex gap-2 border-b pb-2 mb-4 overflow-x-auto">
            <button class="settings-tab-custom px-4 py-2 rounded-xl text-sm font-medium transition active" data-tab="appearance" style="background-color: <?php echo $primaryColor; ?>; color: white;">تنظیمات ظاهری</button>
            <button class="settings-tab-custom px-4 py-2 rounded-xl text-sm font-medium transition" data-tab="grid" style="color: #374151;">تنظیمات ستون‌بندی</button>
            <button class="settings-tab-custom px-4 py-2 rounded-xl text-sm font-medium transition" data-tab="colors" style="color: #374151;">رنگ آیکون‌ها</button>
            <button class="settings-tab-custom px-4 py-2 rounded-xl text-sm font-medium transition" data-tab="sidebar" style="color: #374151;">رنگ سایدبار</button>
            <button class="settings-tab-custom px-4 py-2 rounded-xl text-sm font-medium transition" data-tab="card" style="color: #374151;">تنظیمات کارت</button>
            <button class="settings-tab-custom px-4 py-2 rounded-xl text-sm font-medium transition" data-tab="video" style="color: #374151;">ویدئو</button>
            <button class="settings-tab-custom px-4 py-2 rounded-xl text-sm font-medium transition" data-tab="password" style="color: #374151;">تغییر رمز</button>
        </div>
        
        <div id="tab-appearance" class="settings-tab-content">
            <div class="space-y-4">
                <div class="mb-4"><label class="form-label">تم‌های آماده</label>
                    <div class="flex flex-wrap gap-3">
                        <div class="color-preset w-10 h-10 rounded-full border-2 border-gray-300" style="background-color: #6d28d9;" data-color="#6d28d9" data-sidebar="#6d28d9" data-text="#ffffff" data-body="#f9fafb"></div>
                        <div class="color-preset w-10 h-10 rounded-full border-2 border-gray-300" style="background-color: #3b82f6;" data-color="#3b82f6" data-sidebar="#3b82f6" data-text="#ffffff" data-body="#eff6ff"></div>
                        <div class="color-preset w-10 h-10 rounded-full border-2 border-gray-300" style="background-color: #ec4899;" data-color="#ec4899" data-sidebar="#ec4899" data-text="#ffffff" data-body="#fdf2f8"></div>
                        <div class="color-preset w-10 h-10 rounded-full border-2 border-gray-300" style="background-color: #10b981;" data-color="#10b981" data-sidebar="#10b981" data-text="#ffffff" data-body="#ecfdf5"></div>
                        <div class="color-preset w-10 h-10 rounded-full border-2 border-gray-300" style="background-color: #f59e0b;" data-color="#f59e0b" data-sidebar="#f59e0b" data-text="#ffffff" data-body="#fffbeb"></div>
                        <div class="color-preset w-10 h-10 rounded-full border-2 border-gray-300" style="background-color: #1e293b;" data-color="#1e293b" data-sidebar="#1e293b" data-text="#e2e8f0" data-body="#0f172a"></div>
                    </div>
                </div>
                <div class="grid grid-cols-2 gap-4">
                    <div><label class="form-label">رنگ اصلی (دکمه‌ها)</label><input type="color" id="primaryColorCustom" class="w-full h-10 rounded cursor-pointer" value="<?php echo $primaryColor; ?>"></div>
                    <div><label class="form-label">رنگ پس‌زمینه اصلی</label><input type="color" id="bodyBgCustom" class="w-full h-10 rounded cursor-pointer" value="<?php echo $bodyBgColor; ?>"></div>
                    <div><label class="form-label">پس‌زمینه کارت‌ها</label><input type="color" id="cardBgCustom" class="w-full h-10 rounded cursor-pointer" value="<?php echo $cardBgColor; ?>"></div>
                    <div><label class="form-label">رنگ متن کارت‌ها</label><input type="color" id="cardTextCustom" class="w-full h-10 rounded cursor-pointer" value="<?php echo $cardTextColor; ?>"></div>
                    <div><label class="form-label">اندازه فونت پایه</label><input type="number" id="fontSizeCustom" class="w-full h-10 rounded px-3 bg-gray-100" value="<?php echo $fontSizeBase; ?>"></div>
                </div>
                <button id="saveAppearanceBtn" class="w-full text-white py-2 rounded-xl mt-3" style="background: <?php echo $primaryColor; ?>;">ذخیره تنظیمات ظاهری</button>
            </div>
        </div>
        
        <div id="tab-grid" class="settings-tab-content hidden">
            <div class="space-y-4">
                <div class="grid grid-cols-3 gap-4">
                    <div><label class="form-label">ستون موبایل</label><select id="gridColsMobileCustom" class="w-full p-2 rounded bg-gray-100"><option value="1">1</option><option value="2" <?php echo $gridColsMobile == 2 ? 'selected' : ''; ?>>2</option><option value="3" <?php echo $gridColsMobile == 3 ? 'selected' : ''; ?>>3</option></select></div>
                    <div><label class="form-label">ستون تبلت</label><select id="gridColsTabletCustom" class="w-full p-2 rounded bg-gray-100"><option value="2">2</option><option value="3" <?php echo $gridColsTablet == 3 ? 'selected' : ''; ?>>3</option><option value="4" <?php echo $gridColsTablet == 4 ? 'selected' : ''; ?>>4</option></select></div>
                    <div><label class="form-label">ستون دسکتاپ</label><select id="gridColsDesktopCustom" class="w-full p-2 rounded bg-gray-100"><option value="4">4</option><option value="5">5</option><option value="6" <?php echo $gridColsDesktop == 6 ? 'selected' : ''; ?>>6</option><option value="7">7</option><option value="8">8</option></select></div>
                </div>
                <button id="saveGridBtn" class="w-full text-white py-2 rounded-xl" style="background: <?php echo $primaryColor; ?>;">ذخیره تنظیمات ستون‌بندی</button>
            </div>
        </div>
        
        <div id="tab-colors" class="settings-tab-content hidden">
            <div class="space-y-4">
                <div><label class="form-label">رنگ آیکون‌های سایدبار</label><input type="color" id="iconColorCustom" class="w-full h-10 rounded cursor-pointer" value="<?php echo getSetting('icon_color', '#6d28d9'); ?>"></div>
                <div><label class="form-label">رنگ آیکون‌های کارت‌ها</label><input type="color" id="cardIconColorCustom" class="w-full h-10 rounded cursor-pointer" value="<?php echo getSetting('card_icon_color', '#6d28d9'); ?>"></div>
                <button id="saveIconColorBtn" class="w-full text-white py-2 rounded-xl" style="background: <?php echo $primaryColor; ?>;">ذخیره رنگ آیکون‌ها</button>
            </div>
        </div>
        
        <div id="tab-sidebar" class="settings-tab-content hidden">
            <div class="space-y-4">
                <div><label class="form-label">رنگ پس‌زمینه سایدبار</label><input type="color" id="sidebarBgCustom" class="w-full h-10 rounded cursor-pointer" value="<?php echo $sidebarBgColor; ?>"></div>
                <div><label class="form-label">رنگ متن سایدبار و منو همبرگری</label><input type="color" id="sidebarTextCustom" class="w-full h-10 rounded cursor-pointer" value="<?php echo $sidebarTextColor; ?>"></div>
                <button id="saveSidebarBtn" class="w-full text-white py-2 rounded-xl mt-3" style="background: <?php echo $primaryColor; ?>;">ذخیره تنظیمات سایدبار</button>
            </div>
        </div>
        
        <div id="tab-card" class="settings-tab-content hidden">
            <div class="space-y-4">
                <div><label class="form-label">شماره کارت</label><input type="text" id="cardNumberSetting" class="w-full px-3 py-2 rounded-xl bg-gray-50 border" value="<?php echo $cardNumber; ?>"></div>
                <div><label class="form-label">نام صاحب کارت</label><input type="text" id="cardOwnerSetting" class="w-full px-3 py-2 rounded-xl bg-gray-50 border" value="<?php echo $cardOwner; ?>"></div>
                <button id="saveCardBtn" class="w-full text-white py-2 rounded-xl" style="background: <?php echo $primaryColor; ?>;">ذخیره تنظیمات کارت</button>
            </div>
        </div>
        
        <div id="tab-video" class="settings-tab-content hidden">
            <div class="space-y-4">
                <div class="bg-blue-50 border border-blue-200 rounded-xl p-3 mb-2">
                    <p class="text-blue-800 text-sm flex items-center gap-2"><i class="fas fa-video"></i> ویدئوی معرفی دمو</p>
                    <p class="text-blue-600 text-xs mt-1">ویدئوی دمو در صفحه ورود و دکمه شناور قابل مشاهده است</p>
                </div>
                <div>
                    <label class="form-label">آپلود ویدئو جدید</label>
                    <div class="file-upload-wrapper">
                        <input type="file" id="videoFileInput" accept="video/mp4,video/mov,video/avi">
                        <div class="file-upload-label"><i class="fas fa-upload"></i><span>انتخاب فایل ویدئو (MP4)</span></div>
                    </div>
                    <div id="videoPreview" class="mt-2 hidden"><video class="w-full rounded-xl max-h-40" controls></video></div>
                    <button id="uploadVideoBtn" class="w-full text-white py-2 rounded-xl mt-3" style="background: <?php echo $primaryColor; ?>;"><i class="fas fa-cloud-upload-alt"></i> آپلود ویدئو</button>
                </div>
                <div class="border-t border-gray-200 my-2"></div>
                <div>
                    <label class="form-label">لینک ویدئوی آنلاین (YouTube/Vimeo/مستقیم)</label>
                    <input type="text" id="videoUrlSetting" class="w-full px-3 py-2 rounded-xl bg-gray-50 border" value="<?php echo $introVideoUrl; ?>" placeholder="https://example.com/video.mp4">
                    <button id="saveVideoUrlBtn" class="w-full text-white py-2 rounded-xl mt-2" style="background: #3b82f6;"><i class="fas fa-link"></i> ذخیره لینک</button>
                </div>
                <?php if ($demoVideoBase64 || $demoVideoPath): ?>
                <div class="border-t border-gray-200 my-2"></div>
                <div>
                    <label class="form-label">ویدئوی فعلی</label>
                    <?php if ($demoVideoPath): ?>
                    <video class="w-full rounded-xl max-h-40" controls src="<?php echo $demoVideoPath; ?>"></video>
                    <?php elseif ($demoVideoBase64): ?>
                    <video class="w-full rounded-xl max-h-40" controls src="<?php echo $demoVideoBase64; ?>"></video>
                    <?php endif; ?>
                    <button id="deleteVideoBtn" class="w-full text-white py-2 rounded-xl mt-2" style="background: #ef4444;"><i class="fas fa-trash-alt"></i> حذف ویدئو</button>
                </div>
                <?php endif; ?>
            </div>
        </div>
        
        <div id="tab-password" class="settings-tab-content hidden">
            <div class="space-y-4">
                <div class="bg-amber-50 border border-amber-200 rounded-xl p-3"><p class="text-amber-800 text-sm">تغییر رمز عبور مدیر سیستم</p></div>
                <input type="password" id="adminOldPass" class="w-full px-3 py-2 rounded-xl bg-gray-50 border" placeholder="رمز فعلی">
                <input type="password" id="adminNewPass" class="w-full px-3 py-2 rounded-xl bg-gray-50 border" placeholder="رمز جدید (حداقل 4 کاراکتر)">
                <input type="password" id="adminConfirmPass" class="w-full px-3 py-2 rounded-xl bg-gray-50 border" placeholder="تکرار رمز جدید">
                <div id="adminPassMsg" class="text-xs text-center text-red-500"></div>
                <button id="saveAdminPassBtn" class="w-full text-white py-2 rounded-xl" style="background: <?php echo $primaryColor; ?>;">تغییر رمز عبور مدیر</button>
            </div>
        </div>
    </div>
</div>

<div id="priceModal" class="fixed inset-0 z-[1000] flex items-center justify-center hidden">
    <div class="rounded-2xl p-6 w-full max-w-md bg-white border">
        <div class="flex justify-between items-center mb-4"><h3 class="text-xl font-bold">تغییر قیمت‌ها</h3><button class="close-modal-btn w-8 h-8 rounded-full bg-gray-100"><i class="fas fa-times"></i></button></div>
        <div class="space-y-4">
            <div><label class="form-label">قیمت پایه اشتراک (تومان)</label><input type="number" id="monthlyPriceInput" class="w-full px-3 py-2 rounded-xl bg-gray-50 border" value="<?php echo $monthlyPrice; ?>"></div>
            <div><label class="form-label">قیمت خرید اپلیکیشن (تومان)</label><input type="number" id="appPriceInput" class="w-full px-3 py-2 rounded-xl bg-gray-50 border" value="<?php echo $appPrice; ?>"></div>
            <button id="savePricesBtn" class="w-full text-white py-2 rounded-xl" style="background: <?php echo $primaryColor; ?>;">ذخیره</button>
        </div>
    </div>
</div>

<div id="usersModal" class="fixed inset-0 z-[1000] flex items-center justify-center hidden">
    <div class="rounded-2xl p-6 w-full max-w-3xl max-h-[85vh] overflow-y-auto bg-white border">
        <div class="flex justify-between items-center mb-4">
            <h3 class="text-xl font-bold">مدیریت کاربران</h3>
            <button class="close-modal-btn w-8 h-8 rounded-full bg-gray-100"><i class="fas fa-times"></i></button>
        </div>
        
        <div class="bg-gray-50 rounded-xl p-4 mb-4">
            <h4 class="font-semibold mb-2">افزودن کاربر جدید</h4>
            <div class="grid grid-cols-1 md:grid-cols-3 gap-3">
                <input type="text" id="newUserMobile" class="px-3 py-2 rounded-xl bg-white border" placeholder="شماره موبایل">
                <input type="text" id="newUserName" class="px-3 py-2 rounded-xl bg-white border" placeholder="نام کاربر">
                <div class="flex gap-2">
                    <input type="password" id="newUserPass" class="flex-1 px-3 py-2 rounded-xl bg-white border" placeholder="رمز عبور (۴ رقم)" maxlength="4">
                    <button id="addUserBtn" class="px-4 text-white rounded-xl" style="background: #10b981;">افزودن</button>
                </div>
            </div>
        </div>
        
        <div class="flex justify-between items-center mb-3">
            <h4 class="font-semibold">لیست کاربران</h4>
            <div class="relative w-64">
                <i class="fas fa-search absolute right-3 top-1/2 transform -translate-y-1/2 text-gray-400 text-sm" style="left: 10px;top: 24%;"></i>
                <input type="text" id="searchUserInput" class="w-48 pr-9 pl-3 py-1.5 rounded-lg bg-gray-100 border border-gray-200 focus:border-<?php echo $primaryColor; ?> focus:outline-none text-sm" placeholder="جستجو...">
            </div>
        </div>
        
        <div id="usersListContainer" class="space-y-2 max-h-64 overflow-y-auto"></div>
    </div>
</div>

<div id="receiptsModal" class="fixed inset-0 z-[1000] flex items-center justify-center hidden">
    <div class="rounded-2xl p-6 w-full max-w-3xl max-h-[85vh] overflow-y-auto bg-white border">
        <div class="flex justify-between items-center mb-4"><h3 class="text-xl font-bold">رسیدهای کاربران</h3><button class="close-modal-btn w-8 h-8 rounded-full bg-gray-100"><i class="fas fa-times"></i></button></div>
        <div id="receiptsListContainer" class="space-y-4"></div>
    </div>
</div>

<div id="walletChargesModal" class="fixed inset-0 z-[1000] flex items-center justify-center hidden">
    <div class="rounded-2xl p-6 w-full max-w-3xl max-h-[85vh] overflow-y-auto bg-white border">
        <div class="flex justify-between items-center mb-4"><h3 class="text-xl font-bold">درخواست‌های شارژ کیف پول</h3><button class="close-modal-btn w-8 h-8 rounded-full bg-gray-100"><i class="fas fa-times"></i></button></div>
        <div id="walletChargesList" class="space-y-3"></div>
    </div>
</div>

<div id="ticketsModal" class="fixed inset-0 z-[1000] flex items-center justify-center hidden">
    <div class="rounded-2xl p-6 w-full max-w-3xl max-h-[85vh] overflow-y-auto bg-white border">
        <div class="flex justify-between items-center mb-4">
            <h3 id="ticketsModalTitle" class="text-xl font-bold">تیکت‌ها</h3>
            <button class="close-modal-btn w-8 h-8 rounded-full bg-gray-100"><i class="fas fa-times"></i></button>
        </div>
        <input type="text" id="ticketsSearch" class="w-full px-3 py-2 rounded-xl bg-gray-50 border mb-3 search-input" placeholder="جستجوی تیکت...">
        <div id="ticketsListContainer" class="space-y-3 max-h-[55vh] overflow-y-auto"></div>
        <?php if (!$isAdmin): ?>
        <button id="newTicketBtn" class="mt-4 w-full text-white py-2 rounded-xl" style="background: <?php echo $primaryColor; ?>;">+ تیکت جدید</button>
        <?php endif; ?>
    </div>
</div>

<div id="newTicketModal" class="fixed inset-0 z-[1000] flex items-center justify-center hidden">
    <div class="rounded-2xl p-6 w-full max-w-lg bg-white border">
        <div class="flex justify-between items-center mb-4"><h3 class="text-xl font-bold">تیکت جدید</h3><button class="close-modal-btn w-8 h-8 rounded-full bg-gray-100"><i class="fas fa-times"></i></button></div>
        <input type="text" id="ticketTitle" class="w-full px-3 py-2 rounded-xl bg-gray-50 border mb-3" placeholder="عنوان تیکت">
        <textarea id="ticketDesc" rows="4" class="w-full px-3 py-2 rounded-xl bg-gray-50 border mb-3" placeholder="شرح مشکل"></textarea>
        <button id="submitTicketBtn" class="w-full text-white py-2 rounded-xl" style="background: <?php echo $primaryColor; ?>;">ارسال</button>
    </div>
</div>

<div id="replyTicketModal" class="fixed inset-0 z-[1000] flex items-center justify-center hidden">
    <div class="rounded-2xl p-6 w-full max-w-lg bg-white border">
        <div class="flex justify-between items-center mb-4"><h3 class="text-xl font-bold">پاسخ به تیکت</h3><button class="close-modal-btn w-8 h-8 rounded-full bg-gray-100"><i class="fas fa-times"></i></button></div>
        <div id="ticketInfoPreview" class="bg-gray-50 rounded-xl p-3 mb-4 text-sm"></div>
        <div id="repliesContainer" class="mb-3 max-h-40 overflow-y-auto space-y-2"></div>
        <textarea id="replyText" rows="3" class="w-full px-3 py-2 rounded-xl bg-gray-50 border mb-3" placeholder="پاسخ شما..."></textarea>
        <button id="sendReplyBtn" class="w-full text-white py-2 rounded-xl" style="background: <?php echo $primaryColor; ?>;">ارسال پاسخ</button>
    </div>
</div>

<div id="backupModal" class="fixed inset-0 z-[1000] flex items-center justify-center hidden">
    <div class="rounded-2xl p-6 w-96 bg-white border">
        <div class="flex justify-between items-center mb-4"><h3 class="text-xl font-bold">پشتیبان‌گیری</h3><button class="close-modal-btn w-8 h-8 rounded-full bg-gray-100"><i class="fas fa-times"></i></button></div>
        <button id="backupBtn" class="w-full text-white py-2 rounded-xl mb-3" style="background: <?php echo $primaryColor; ?>;">📥 دریافت فایل پشتیبان</button>
        <div class="file-upload-wrapper mb-3"><input type="file" id="restoreFile" accept=".json"><div class="file-upload-label"><i class="fas fa-upload"></i><span>بازیابی از فایل</span></div></div>
        <div id="backupMsg" class="mt-2 text-xs text-center"></div>
    </div>
</div>

<div id="aboutModal" class="fixed inset-0 z-[1000] flex items-center justify-center hidden">
    <div class="rounded-2xl p-6 w-full max-w-lg bg-white border">
        <div class="flex justify-between items-center mb-4"><h3 class="text-xl font-bold">درباره ما</h3><button class="close-modal-btn w-8 h-8 rounded-full bg-gray-100"><i class="fas fa-times"></i></button></div>
        <textarea id="aboutText" rows="5" class="w-full px-3 py-2 rounded-xl bg-gray-50 border mb-3"><?php echo htmlspecialchars($aboutText); ?></textarea>
        <button id="saveAboutBtn" class="w-full text-white py-2 rounded-xl" style="background: <?php echo $primaryColor; ?>;">ذخیره</button>
    </div>
</div>

<div id="supportModal" class="fixed inset-0 z-[1000] flex items-center justify-center hidden">
    <div class="rounded-2xl p-6 w-80 text-center bg-white border">
        <i class="fas fa-headset text-5xl mb-3" style="color: <?php echo $primaryColor; ?>;"></i>
        <h3 class="text-lg font-bold mb-2">پشتیبانی</h3>
        <p class="text-sm mb-3">شماره تماس</p>
        <a href="tel:09372521145" class="inline-block text-white px-5 py-2 rounded-xl text-sm" style="background: <?php echo $primaryColor; ?>;">09372521145</a>
        <button class="close-modal-btn w-full mt-4 py-2 rounded-xl bg-gray-100">بستن</button>
    </div>
</div>

<div id="groupCarsModal" class="fixed inset-0 z-[1000] flex items-center justify-center hidden">
    <div class="rounded-2xl p-6 w-full max-w-4xl max-h-[85vh] overflow-y-auto bg-white border">
        <div class="flex justify-between items-center mb-4"><h3 id="groupTitle" class="text-xl font-bold">خودروهای گروه</h3><button class="close-modal-btn w-8 h-8 rounded-full bg-gray-100"><i class="fas fa-times"></i></button></div>
        <input type="text" id="groupSearch" class="w-full px-3 py-2 rounded-xl bg-gray-50 border mb-3 search-input" placeholder="جستجوی خودرو...">
        <div id="groupCarsList" class="space-y-3 max-h-[55vh] overflow-y-auto"></div>
    </div>
</div>

<div id="carFormModal" class="fixed inset-0 z-[1000] flex items-center justify-center hidden">
    <div class="rounded-2xl p-6 w-full max-w-2xl max-h-[85vh] overflow-y-auto bg-white border">
        <div class="flex justify-between items-center mb-4"><h3 id="carFormTitle" class="text-xl font-bold">ثبت خودرو</h3><button class="close-modal-btn w-8 h-8 rounded-full bg-gray-100"><i class="fas fa-times"></i></button></div>
        <form id="carForm" class="space-y-4">
            <div><label class="form-label">گروه خودرو *</label>
            <select id="carGroup" class="form-input-custom w-full" required>
                <option value="">انتخاب گروه</option>
                <option>ایران خودرو</option>
                <option>سایپا</option>
                <option>کرمان موتور</option>
                <option>مدیران خودرو</option>
                <option>بهمن موتور</option>
                <option>پارس خودرو</option>
                <option>وارداتی جدید</option>
                <option>موتور سیکلت</option>
                <option>وانت و پیکاپ</option>
                <option>سنگین و نیمه‌سنگین</option>
                <option>راه‌سازی و کشاورزی</option>
                <option>اتوبوس و مینی‌بوس</option>
                <option>سایر گروه ها</option>
            </select>
            </div>
            <div><label class="form-label">نام خودرو *</label><input type="text" id="carName" class="form-input-custom w-full" required></div>
            <div><label class="form-label">مدل خودرو</label><input type="text" id="carModel" class="form-input-custom w-full"></div>
            <div><label class="form-label">محل حک شماره موتور</label><input type="text" id="engineLocation" class="form-input-custom w-full"></div>
            <div><label class="form-label">فرمت شماره موتور</label><input type="text" id="engineFormat" class="form-input-custom w-full"></div>
            <div><label class="form-label">محل حک شماره شاسی</label><input type="text" id="chassisLocation" class="form-input-custom w-full"></div>
            <div><label class="form-label">فرمت شماره شاسی</label><input type="text" id="chassisFormat" class="form-input-custom w-full"></div>
            <div><label class="form-label">محل نصب پلاکت مشخصات</label><input type="text" id="plateSpecLoc" class="form-input-custom w-full"></div>
            <div><label class="form-label">محل نصب پلاکت شاسی</label><input type="text" id="plateChassisLoc" class="form-input-custom w-full"></div>
            <div><label class="form-label">محل نصب لیبل</label><input type="text" id="labelLoc" class="form-input-custom w-full"></div>
            <div><label class="form-label">محل نصب VIN</label><input type="text" id="vinLoc" class="form-input-custom w-full"></div>
            <div><label class="form-label">توضیحات</label><textarea id="otherDesc" rows="2" class="form-input-custom w-full"></textarea></div>
            <div class="flex gap-2"><button type="submit" class="flex-1 text-white py-2 rounded-xl" style="background: <?php echo $primaryColor; ?>;">ذخیره</button><button type="button" class="close-modal-btn flex-1 py-2 rounded-xl bg-gray-100">انصراف</button></div>
        </form>
    </div>
</div>

<div id="galleryModal" class="fixed inset-0 z-[1000] flex items-center justify-center hidden">
    <div class="rounded-2xl p-6 w-full max-w-3xl max-h-[85vh] overflow-y-auto bg-white border">
        <div class="flex justify-between items-center mb-4"><h3 class="text-xl font-bold">مستندات تصویری</h3><button class="close-modal-btn w-8 h-8 rounded-full bg-gray-100"><i class="fas fa-times"></i></button></div>
        <input type="text" id="gallerySearch" class="w-full px-3 py-2 rounded-xl bg-gray-50 border mb-3 search-input" placeholder="جستجوی تصاویر...">
        <div id="galleryContainer" class="space-y-3 max-h-[55vh] overflow-y-auto"></div>
        <button id="addImageBtn" class="mt-4 w-full text-white py-2 rounded-xl" style="background: <?php echo $primaryColor; ?>;">+ افزودن تصویر جدید</button>
    </div>
</div>

<div id="imageUploadModal" class="fixed inset-0 z-[1000] flex items-center justify-center hidden">
    <div class="rounded-2xl p-6 w-full max-w-md bg-white border">
        <div class="flex justify-between items-center mb-4"><h3 class="text-xl font-bold">ثبت تصویر</h3><button class="close-modal-btn w-8 h-8 rounded-full bg-gray-100"><i class="fas fa-times"></i></button></div>
        <div><label class="form-label">نام خودرو</label><input type="text" id="imgCarName" class="w-full px-3 py-2 rounded-xl bg-gray-50 border mb-3"></div>
        <div><label class="form-label">توضیحات</label><textarea id="imgDesc" rows="2" class="w-full px-3 py-2 rounded-xl bg-gray-50 border mb-3"></textarea></div>
        <div class="file-upload-wrapper mb-3"><input type="file" id="imgFile" accept="image/*"><div class="file-upload-label"><i class="fas fa-image"></i><span>انتخاب تصویر</span></div></div>
        <div id="imgPreview" class="mb-3"></div>
        <button id="saveImageBtn" class="w-full text-white py-2 rounded-xl" style="background: <?php echo $primaryColor; ?>;">ذخیره</button>
    </div>
</div>

<div id="fullscreenModal" class="fixed inset-0 bg-black/90 z-[1100] hidden items-center justify-center cursor-pointer">
    <img id="fullscreenImg" class="max-w-[90%] max-h-[90%] object-contain rounded-lg">
</div>

<!-- ============================================================ -->
<!-- مودال مدیریت دانستنی‌ها (فقط برای ادمین) -->
<!-- ============================================================ -->
<div id="manageKnowledgeModal" class="fixed inset-0 z-[1000] flex items-center justify-center hidden">
    <div class="rounded-2xl p-6 w-full max-w-3xl max-h-[85vh] overflow-y-auto bg-white border">
        <div class="flex justify-between items-center mb-4">
            <h3 class="text-xl font-bold">مدیریت دانستنی‌ها</h3>
            <button class="close-modal-btn w-8 h-8 rounded-full bg-gray-100"><i class="fas fa-times"></i></button>
        </div>
        
        <div class="flex justify-between items-center mb-3 flex-wrap gap-2">
            <div class="flex gap-2 flex-wrap">
                <span class="px-3 py-1 text-sm bg-gray-100 rounded-full" id="knowledgeCount">0 مورد</span>
                <select id="knowledgeFilterCategory" class="px-3 py-1 text-sm rounded-lg bg-gray-100 border">
                    <option value="">همه دسته‌ها</option>
                </select>
            </div>
            <div class="relative">
                <i class="fas fa-search absolute right-3 top-1/2 transform -translate-y-1/2 text-gray-400 text-sm"></i>
                <input type="text" id="knowledgeSearchInput" class="w-48 pr-9 pl-3 py-1.5 rounded-lg bg-gray-100 border text-sm" placeholder="جستجو...">
            </div>
        </div>
        
        <div id="knowledgeListContainer" class="space-y-3 max-h-[55vh] overflow-y-auto"></div>
        
        <div class="mt-4 text-center text-sm text-gray-500">
            <i class="fas fa-info-circle"></i> فقط ادمین می‌تواند دانستنی‌ها را حذف کند
        </div>
    </div>
</div>
<!-- ============================================================ -->

<!-- ============================================================ -->
<!-- مودال خودروهای تایید نشده (فقط برای ادمین) -->
<!-- ============================================================ -->
<div id="unverifiedCarsModal" class="fixed inset-0 z-[1000] flex items-center justify-center hidden">
    <div class="rounded-2xl p-6 w-full max-w-4xl max-h-[85vh] overflow-y-auto bg-white border">
        <div class="flex justify-between items-center mb-4">
            <h3 class="text-xl font-bold">خودروهای تایید نشده</h3>
            <button class="close-modal-btn w-8 h-8 rounded-full bg-gray-100"><i class="fas fa-times"></i></button>
        </div>
        <div class="flex justify-between items-center mb-3 flex-wrap gap-2">
            <span class="px-3 py-1 text-sm bg-gray-100 rounded-full" id="unverifiedCount">0 مورد</span>
            <div class="relative">
                <i class="fas fa-search absolute right-3 top-1/2 transform -translate-y-1/2 text-gray-400 text-sm"></i>
                <input type="text" id="unverifiedSearchInput" class="w-48 pr-9 pl-3 py-1.5 rounded-lg bg-gray-100 border text-sm" placeholder="جستجو...">
            </div>
        </div>
        <div id="unverifiedCarsList" class="space-y-3 max-h-[55vh] overflow-y-auto"></div>
    </div>
</div>
<!-- ============================================================ -->

<!-- مودال مدیریت ادمین‌ها -->
<div id="manageAdminsModal" class="fixed inset-0 z-[1000] flex items-center justify-center hidden">
    <div class="rounded-2xl p-6 w-full max-w-2xl max-h-[85vh] overflow-y-auto bg-white border">
        <div class="flex justify-between items-center mb-4"><h3 class="text-xl font-bold">مدیریت ادمین‌ها</h3><button class="close-modal-btn w-8 h-8 rounded-full bg-gray-100"><i class="fas fa-times"></i></button></div>
        <?php if ($isSuperAdmin): ?>
        <div class="bg-gray-50 rounded-xl p-4 mb-4">
            <h4 class="font-semibold mb-2">افزودن ادمین جدید</h4>
            <div class="grid grid-cols-1 md:grid-cols-2 gap-3">
                <input type="text" id="newAdminUsername" class="px-3 py-2 rounded-xl bg-white border" placeholder="نام کاربری">
                <div class="flex gap-2"><input type="password" id="newAdminPass" class="flex-1 px-3 py-2 rounded-xl bg-white border" placeholder="رمز عبور"><button id="addAdminBtn" class="px-4 text-white rounded-xl" style="background: #10b981;">افزودن ادمین</button></div>
            </div>
        </div>
        <?php endif; ?>
        <h4 class="font-semibold mb-2">لیست ادمین‌ها</h4>
        <div id="adminsListContainer" class="space-y-2 max-h-64 overflow-y-auto"></div>
    </div>
</div>

<script>
let isAdmin = <?php echo $isAdmin ? 'true' : 'false'; ?>;
let isSuperAdmin = <?php echo $isSuperAdmin ? 'true' : 'false'; ?>;
let currentUserMobile = '<?php echo htmlspecialchars($currentUser); ?>';
let currentGroup = null;
let editingCarId = null;
let currentReplyTicketId = null;
let allTickets = [];
let allGalleryImages = [];
let allKnowledge = [];

function showToast(msg, isError = false) {
    const toast = $('#toastMsg');
    toast.text(msg);
    toast.css('background', isError ? '#ef4444' : '#10b981');
    toast.addClass('show');
    setTimeout(() => toast.removeClass('show'), 3000);
}

function openModal(id) {
    $('#' + id).removeClass('hidden');
    $('#overlay').removeClass('hidden');
    $('body').css('overflow', 'hidden');
}

function closeModal(id) {
    $('#' + id).addClass('hidden');
    $('#overlay').addClass('hidden');
    $('body').css('overflow', '');
    if (id === 'groupCarsModal' && currentGroup) loadGroupCars();
}

function escapeHtml(str) {
    if (!str) return '';
    return str.replace(/[&<>]/g, m => ({'&':'&amp;','<':'&lt;','>':'&gt;'})[m]);
}

function copyToClipboard(text) {
    navigator.clipboard.writeText(text).then(() => showToast('✅ متن کپی شد')).catch(() => showToast('❌ خطا در کپی', true));
}

function updateReceiptsBadge() {
    $.get('api.php', { action: 'getReceipts' }, function(res) {
        if (res.success) {
            const hasUnread = res.data.filter(r => r.is_viewed == 0).length > 0;
            $('#receiptsBadge, #mobileReceiptsBadge').toggleClass('hidden', !hasUnread);
        }
    }, 'json');
}

function checkUnreadTickets() {
    if (!isAdmin) return;
    $.get('api.php', { action: 'getUnreadTicketsCount' }, function(res) {
        if (res.success && res.count > 0) {
            const badge = $('#unreadTicketsBadge');
            if (badge.length === 0) {
                $('.sidebar-item[data-action="manageTickets"]').append('<span id="unreadTicketsBadge" class="badge-alert mr-2" style="background:#ef4444;">' + res.count + '</span>');
            } else {
                badge.text(res.count).removeClass('hidden');
            }
        } else {
            $('#unreadTicketsBadge').addClass('hidden');
        }
    }, 'json');
}

// ============================================================
// بارگذاری گروه‌ها + کارت خودروهای تایید نشده (فقط ادمین)
// ============================================================
function loadGroups() {
    $.get('api.php', { action: 'getGroups' }, function(res) {
        if (res.success) renderGroups(res.data);
        else showToast(res.message || 'خطا', true);
    }, 'json');
}

function renderGroups(groups) {
    const $grid = $('#groupsGrid');
    $grid.empty();
    
    // ============================================================
    // اضافه کردن کارت خودروهای تایید نشده (فقط برای ادمین)
    // ============================================================
    if (isAdmin) {
        const unverifiedCard = $('<div>').addClass('group-card card-car rounded-xl p-3 shadow-sm border cursor-pointer card-hover text-center')
            .css({ 
                backgroundColor: '<?php echo $cardBgColor; ?>', 
                borderColor: '#ef4444', 
                color: '<?php echo $cardTextColor; ?>', 
                minHeight: '100px', 
                display: 'flex', 
                flexDirection: 'column', 
                alignItems: 'center', 
                justifyContent: 'center', 
                position: 'relative',
                borderWidth: '2px'
            })
            .html(`<i class="fas fa-clock text-2xl mb-2" style="color: #ef4444;"></i>
                   <span class="text-sm font-semibold">خودروهای تایید نشده</span>
                   <span class="group-badge" style="background-color: #ef4444;">جدید</span>`);
        unverifiedCard.click(() => { loadUnverifiedCars(); openModal('unverifiedCarsModal'); });
        $grid.append(unverifiedCard);
    }
    
    // ادامه کد قبلی برای نمایش گروه‌ها
    groups.forEach(g => {
        const card = $('<div>').addClass('group-card card-car rounded-xl p-3 shadow-sm border cursor-pointer card-hover text-center')
            .css({ backgroundColor: '<?php echo $cardBgColor; ?>', borderColor: '#e5e7eb', color: '<?php echo $cardTextColor; ?>', minHeight: '100px', display: 'flex', flexDirection: 'column', alignItems: 'center', justifyContent: 'center', position: 'relative' })
            .html(`<i class="fas fa-${g.icon} text-2xl mb-2" style="color: <?php echo $cardIconColor; ?>;"></i><span class="text-sm font-semibold">${g.name}</span>${g.count > 0 ? `<span class="group-badge">${g.count}</span>` : ''}`);
        if (g.name === 'ثبت تصاویر') card.click(() => openModal('imageUploadModal'));
        else if (g.name === 'مستندات تصویری') card.click(() => { loadGallery(); openModal('galleryModal'); });
        else card.click(() => { currentGroup = g.name; loadGroupCars(); openModal('groupCarsModal'); });
        $grid.append(card);
    });
}

// ============================================================
// دریافت لیست خودروهای تایید نشده
// ============================================================
function loadUnverifiedCars() {
    if (!isAdmin) return;
    $.get('api.php', { action: 'getUnverifiedCars' }, function(res) {
        if (res.success) {
            renderUnverifiedCars(res.data);
            $('#unverifiedCount').text(res.data.length + ' مورد');
        } else {
            showToast(res.message || 'خطا در دریافت اطلاعات', true);
        }
    }, 'json');
}

// ============================================================
// رندر لیست خودروهای تایید نشده
// ============================================================
function renderUnverifiedCars(cars) {
    const $container = $('#unverifiedCarsList');
    if (!cars.length) {
        $container.html('<div class="text-center py-6 text-gray-400">هیچ خودروی تایید نشده‌ای وجود ندارد</div>');
        return;
    }
    
    let html = '';
    cars.forEach(car => {
        const jalaliDate = convertToJalali(car.created_at);
        html += `<div class="rounded-lg p-4 bg-gray-800 border border-red-500/30" data-car-id="${car.id}">
            <div class="flex justify-between items-start flex-wrap gap-2">
                <div class="flex-1">
                    <div class="flex items-center gap-2 flex-wrap">
                        <span class="px-2 py-0.5 text-xs rounded-full bg-red-500/20 text-red-400">تایید نشده · جدید</span>
                        <span class="text-xs text-gray-400">${jalaliDate}</span>
                    </div>
                    <h4 class="font-semibold text-white text-lg mt-1">${escapeHtml(car.car_name)}</h4>
                    ${car.car_model ? `<p class="text-gray-300 text-sm">مدل: ${escapeHtml(car.car_model)}</p>` : ''}
                    ${car.location ? `<p class="text-gray-300 text-sm">📍 ${escapeHtml(car.location)}</p>` : ''}
                    ${car.expert_name ? `<p class="text-gray-300 text-sm">👤 کارشناس: ${escapeHtml(car.expert_name)}</p>` : ''}
                    ${car.description ? `<p class="text-gray-400 text-sm mt-1 line-clamp-2">${escapeHtml(car.description)}</p>` : ''}
                </div>
                <div class="flex gap-2">
                    <button class="delete-unverified-btn text-white px-3 py-1 rounded text-xs" data-id="${car.id}" data-name="${escapeHtml(car.car_name)}" style="background:#ef4444;">
                        <i class="fas fa-trash"></i> حذف
                    </button>
                </div>
            </div>
            <div class="mt-2 grid grid-cols-2 md:grid-cols-3 gap-2 text-xs text-gray-400">
                ${car.car_color ? `<span>🎨 رنگ: ${escapeHtml(car.car_color)}</span>` : ''}
                ${car.police_number ? `<span>🚔 انتظامی: ${escapeHtml(car.police_number)}</span>` : ''}
                ${car.engine_number ? `<span>🔧 موتور: ${escapeHtml(car.engine_number)}</span>` : ''}
                ${car.chassis_number ? `<span>🔩 شاسی: ${escapeHtml(car.chassis_number)}</span>` : ''}
            </div>
        </div>`;
    });
    $container.html(html);
    
    // ============================================================
    // حذف خودروی تایید نشده توسط ادمین
    // ============================================================
    $('.delete-unverified-btn').off('click').on('click', function() {
        const id = $(this).data('id');
        const name = $(this).data('name');
        if (confirm(`آیا از حذف خودروی "${name}" اطمینان دارید؟`)) {
            $.post('api.php', { 
                action: 'deleteUnverifiedCar', 
                id: id 
            }, function(res) {
                if (res.success) {
                    showToast('✅ خودرو با موفقیت حذف شد');
                    loadUnverifiedCars();
                } else {
                    showToast(res.message || 'خطا در حذف', true);
                }
            }, 'json').fail(function() {
                showToast('خطا در ارتباط با سرور', true);
            });
        }
    });
}

// ============================================================
// فیلتر خودروهای تایید نشده
// ============================================================
function filterUnverifiedCars() {
    const searchTerm = $('#unverifiedSearchInput').val().toLowerCase();
    const $items = $('#unverifiedCarsList .rounded-lg');
    $items.each(function() {
        $(this).toggle($(this).text().toLowerCase().includes(searchTerm));
    });
}

function loadGroupCars() {
    $.get('api.php', { action: 'getGroupCars', group: currentGroup }, function(res) {
        if (res.success) renderGroupCars(res.data);
        else showToast(res.message || 'خطا', true);
    }, 'json');
}

function convertToJalali(dateString) {
    if (!dateString || dateString === '-' || dateString === '') return '-';
    
    if (isJalaliDate(dateString)) {
        return dateString;
    }
    
    try {
        let date = new Date(dateString);
        if (isNaN(date.getTime())) {
            let parts = dateString.match(/(\d{4})[/-](\d{1,2})[/-](\d{1,2})/);
            if (parts) {
                date = new Date(parseInt(parts[1]), parseInt(parts[2]) - 1, parseInt(parts[3]));
            }
        }
        if (isNaN(date.getTime())) return dateString;
        
        const year = date.getFullYear();
        const month = date.getMonth() + 1;
        const day = date.getDate();
        
        const g_d_m = [0, 31, 59, 90, 120, 151, 181, 212, 243, 273, 304, 334];
        const gy2 = (month > 2) ? (year + 1) : year;
        
        let days = 355666 + (365 * year) + Math.floor((gy2 + 3) / 4) - Math.floor((gy2 + 99) / 100) + Math.floor((gy2 + 399) / 400) + day + g_d_m[month - 1];
        
        let jy = -1595 + 33 * Math.floor(days / 12053);
        days = days % 12053;
        
        jy += 4 * Math.floor(days / 1461);
        days = days % 1461;
        
        if (days > 365) {
            jy += Math.floor((days - 1) / 365);
            days = (days - 1) % 365;
        }
        
        let jm, jd;
        if (days < 186) {
            jm = 1 + Math.floor(days / 31);
            jd = 1 + (days % 31);
        } else {
            jm = 7 + Math.floor((days - 186) / 30);
            jd = 1 + ((days - 186) % 30);
        }
        
        const hour = date.getHours();
        const minute = date.getMinutes();
        const hourStr = hour.toString().padStart(2, '0');
        const minuteStr = minute.toString().padStart(2, '0');
        
        if (hour === 0 && minute === 0 && !dateString.includes(':')) {
            return `${jy}/${jm.toString().padStart(2, '0')}/${jd.toString().padStart(2, '0')}`;
        }
        return `${jy}/${jm.toString().padStart(2, '0')}/${jd.toString().padStart(2, '0')} ${hourStr}:${minuteStr}`;
    } catch(e) {
        console.log('Date conversion error:', e);
        return dateString;
    }
}

function isJalaliDate(dateString) {
    if (typeof dateString !== 'string') return false;
    const match = dateString.match(/^(\d{4})\/(\d{2})\/(\d{2})/);
    if (match) {
        const year = parseInt(match[1]);
        return year >= 1300 && year <= 1500;
    }
    return false;
}

function renderGroupCars(cars) {
    const $container = $('#groupCarsList');
    if (!cars.length) {
        $container.html('<div class="text-center py-6 text-gray-400">هیچ خودرویی یافت نشد</div>');
        return;
    }
    let html = '';
    cars.forEach(car => {
        const showActions = isAdmin || (!car.is_seed && car.created_by_username === currentUserMobile);
        const jalaliDate = convertToJalali(car.created_at);
        html += `<div class="rounded-lg p-3 bg-gray-800">
                    <div class="flex justify-between items-start mb-2 flex-wrap gap-2">
                        <div>
                            <h4 class="font-semibold text-white" style="font-size: 16px;">${escapeHtml(car.car_name)}</h4>
                            ${car.car_model ? `<p style="font-size: 15px !important; margin-top: 4px;" class="text-gray-400">مدل: ${escapeHtml(car.car_model)}</p>` : ''}
                            ${car.created_by_username ? `<p style="font-size: 15px !important; margin-top: 4px;" class="text-gray-500">ثبت: ${escapeHtml(car.created_by_username)}</p>` : ''}
                        </div>
                        <div class="flex gap-2 flex-wrap">
                            ${showActions ? `
                                <button class="edit-car-btn text-white px-2 py-1 rounded text-xs" data-id="${car.id}" style="background:#f59e0b"><i class="fas fa-edit"></i> ویرایش</button>
                                <button class="delete-car-btn text-white px-2 py-1 rounded text-xs" data-id="${car.id}" style="background:#ef4444"><i class="fas fa-trash"></i> حذف</button>
                            ` : ''}
                            <button class="share-car-btn text-white px-2 py-1 rounded text-xs" 
                                data-name="${escapeHtml(car.car_name)}" 
                                data-model="${escapeHtml(car.car_model || '')}" 
                                data-group="${escapeHtml(car.manufacturer_group || '')}"
                                data-engine-loc="${escapeHtml(car.engine_number_location || '')}"
                                data-engine-format="${escapeHtml(car.engine_number_format || '')}"
                                data-chassis-loc="${escapeHtml(car.chassis_number_location || '')}"
                                data-chassis-format="${escapeHtml(car.chassis_number_format || '')}"
                                data-specs-plate="${escapeHtml(car.specs_plate_location || '')}"
                                data-chassis-plate="${escapeHtml(car.chassis_plate_location || '')}"
                                data-label="${escapeHtml(car.label_location || '')}"
                                data-vin="${escapeHtml(car.vin_location || '')}"
                                data-notes="${escapeHtml(car.other_notes || '')}"
                                style="background: <?php echo $primaryColor; ?>">
                                <i class="fas fa-share-alt"></i> اشتراک
                            </button>
                        </div>
                    </div>
                    <table class="car-detail-table w-full" style="font-size: 14px;">
                        <tbody>
                            <tr><td style="width:35%; padding: 8px;">نام خودرو</td><td style="padding: 8px;">${escapeHtml(car.car_name)}</td></tr>
                            <tr><td style="padding: 8px;">گروه خودرو</td><td style="padding: 8px;">${escapeHtml(car.manufacturer_group || '-')}</td></tr>
                            ${car.car_model ? `<tr><td style="padding: 8px;">مدل خودرو</td><td style="padding: 8px;">${escapeHtml(car.car_model)}</td></tr>` : ''}
                            ${car.engine_number_location ? `<tr><td style="padding: 8px;">محل حک موتور</td><td style="padding: 8px;">${escapeHtml(car.engine_number_location)}</td></tr>` : ''}
                            ${car.engine_number_format ? `<tr><td style="padding: 8px;">فرمت موتور</td><td style="padding: 8px;">${escapeHtml(car.engine_number_format)}</td></tr>` : ''}
                            ${car.chassis_number_location ? `<tr><td style="padding: 8px;">محل حک شاسی</td><td style="padding: 8px;">${escapeHtml(car.chassis_number_location)}</td></tr>` : ''}
                            ${car.chassis_number_format ? `<tr><td style="padding: 8px;">فرمت شاسی</td><td style="padding: 8px;">${escapeHtml(car.chassis_number_format)}</td></tr>` : ''}
                            ${car.specs_plate_location ? `<tr><td style="padding: 8px;">پلاکت مشخصات</td><td style="padding: 8px;">${escapeHtml(car.specs_plate_location)}</td></tr>` : ''}
                            ${car.chassis_plate_location ? `<tr><td style="padding: 8px;">پلاکت شاسی</td><td style="padding: 8px;">${escapeHtml(car.chassis_plate_location)}</td></tr>` : ''}
                            ${car.label_location ? `<tr><td style="padding: 8px;">محل لیبل</td><td style="padding: 8px;">${escapeHtml(car.label_location)}</td></tr>` : ''}
                            ${car.vin_location ? `<tr><td style="padding: 8px;">محل VIN</td><td style="padding: 8px;">${escapeHtml(car.vin_location)}</td></tr>` : ''}
                            ${car.other_notes ? `<tr><td style="padding: 8px;">توضیحات</td><td style="padding: 8px;">${escapeHtml(car.other_notes)}</td></tr>` : ''}
                            <tr><td style="padding: 8px;">تاریخ ثبت</td><td style="padding: 8px;">${jalaliDate}</td></tr>
                        </tbody>
                    </table>
                </div>`;
    });
    $container.html(html);
    
    $('.edit-car-btn').click(function() { loadCarForEdit($(this).data('id')); });
    $('.delete-car-btn').click(function() {
        if (confirm('حذف خودرو؟')) {
            $.post('api.php', { action: 'deleteVehicle', id: $(this).data('id') }, function(res) {
                if (res.success) { showToast('حذف شد'); loadGroupCars(); loadGroups(); }
                else showToast(res.message, true);
            }, 'json');
        }
    });
    $('.share-car-btn').click(function() {
        const btn = $(this);
        let shareText = `🚗 **${btn.data('name')}**\n`;
        shareText += `🏭 گروه: ${btn.data('group') || '-'}\n`;
        if (btn.data('model')) shareText += `📅 مدل: ${btn.data('model')}\n`;
        shareText += `\n🔧 **مشخصات موتور:**\n`;
        shareText += `📍 محل حک موتور: ${btn.data('engineLoc') || '-'}\n`;
        shareText += `📝 فرمت موتور: ${btn.data('engineFormat') || '-'}\n`;
        shareText += `\n🔩 **مشخصات شاسی:**\n`;
        shareText += `📍 محل حک شاسی: ${btn.data('chassisLoc') || '-'}\n`;
        shareText += `📝 فرمت شاسی: ${btn.data('chassisFormat') || '-'}\n`;
        shareText += `\n🏷️ **پلاکت‌ها:**\n`;
        shareText += `📄 پلاکت مشخصات: ${btn.data('specsPlate') || '-'}\n`;
        shareText += `📄 پلاکت شاسی: ${btn.data('chassisPlate') || '-'}\n`;
        shareText += `\n📍 **سایر موارد:**\n`;
        shareText += `🏷️ محل لیبل: ${btn.data('label') || '-'}\n`;
        shareText += `🔢 محل VIN: ${btn.data('vin') || '-'}\n`;
        if (btn.data('notes')) {
            shareText += `\n📝 **توضیحات:**\n${btn.data('notes')}\n`;
        }
        shareText += `\n——————————\n🌐 www.esalatcar.ir`;
        
        if (navigator.share) {
            navigator.share({
                title: 'اطلاعات خودرو - اصالت خودرو',
                text: shareText
            }).catch((err) => {
                console.log('Share error:', err);
                copyToClipboard(shareText);
            });
        } else {
            copyToClipboard(shareText);
            showToast('مرورگر شما از اشتراک گذاری پشتیبانی نمی‌کند. متن کپی شد.');
        }
    });
}

function loadCarForEdit(id) {
    $.get('api.php', { action: 'getVehicle', id: id }, function(res) {
        if (res.success) {
            const car = res.data;
            editingCarId = car.id;
            $('#carFormTitle').text('ویرایش خودرو');
            $('#carGroup').val(car.manufacturer_group);
            $('#carName').val(car.car_name);
            $('#carModel').val(car.car_model || '');
            $('#engineLocation').val(car.engine_number_location || '');
            $('#engineFormat').val(car.engine_number_format || '');
            $('#chassisLocation').val(car.chassis_number_location || '');
            $('#chassisFormat').val(car.chassis_number_format || '');
            $('#plateSpecLoc').val(car.specs_plate_location || '');
            $('#plateChassisLoc').val(car.chassis_plate_location || '');
            $('#labelLoc').val(car.label_location || '');
            $('#vinLoc').val(car.vin_location || '');
            $('#otherDesc').val(car.other_notes || '');
            openModal('carFormModal');
        } else showToast(res.message, true);
    }, 'json');
}

function saveCar(e) {
    e.preventDefault();
    const data = {
        action: 'saveVehicle', id: editingCarId,
        manufacturer_group: $('#carGroup').val(), car_name: $('#carName').val().trim(),
        car_model: $('#carModel').val().trim(), engine_number_location: $('#engineLocation').val().trim(),
        engine_number_format: $('#engineFormat').val().trim(), chassis_number_location: $('#chassisLocation').val().trim(),
        chassis_number_format: $('#chassisFormat').val().trim(), specs_plate_location: $('#plateSpecLoc').val().trim(),
        chassis_plate_location: $('#plateChassisLoc').val().trim(), label_location: $('#labelLoc').val().trim(),
        vin_location: $('#vinLoc').val().trim(), other_notes: $('#otherDesc').val().trim()
    };
    if (!data.manufacturer_group || !data.car_name) { showToast('لطفاً گروه و نام خودرو را وارد کنید', true); return; }
    $.post('api.php', data, function(res) {
        if (res.success) {
            showToast('خودرو ذخیره شد');
            closeModal('carFormModal');
            $('#carForm')[0].reset();
            editingCarId = null;
            loadGroups();
            if (currentGroup) loadGroupCars();
        } else showToast(res.message, true);
    }, 'json');
}

function loadGallery() {
    $.get('api.php', { action: 'getGallery' }, function(res) {
        if (res.success) { allGalleryImages = res.data; renderGallery(allGalleryImages); }
        else showToast(res.message, true);
    }, 'json');
}

function renderGallery(images) {
    const $container = $('#galleryContainer');
    if (!images.length) { $container.html('<div class="text-center py-6 text-gray-400">هیچ تصویری وجود ندارد</div>'); return; }
    let html = '';
    const sortedImages = [...images].reverse();
    sortedImages.forEach(img => {
        const isOwner = !isAdmin && img.created_by_username === currentUserMobile;
        const isPublic = Number(img.is_public) === 1;
        html += `<div class="rounded-lg p-3 flex items-center gap-3 bg-gray-800"><img src="${img.file_path}" class="w-14 h-14 object-cover rounded cursor-pointer gallery-img" data-full="${img.file_path}"><div class="flex-1"><div class="font-semibold text-white">${escapeHtml(img.vehicle_name || 'بدون نام')} ${isPublic ? '<span class="text-green-400 text-xs">منتشر شده</span>' : '<span class="text-amber-300 text-xs">جدید · در انتظار انتشار</span>'}</div><div class="text-xs text-gray-400">${escapeHtml(img.description || '')}</div></div><div class="flex gap-2">${!isPublic ? `<button class="publish-image-btn text-white px-2 py-1 rounded text-xs" data-id="${img.id}" style="background:#16a34a">انتشار</button>` : `<button class="unpublish-image-btn text-white px-2 py-1 rounded text-xs" data-id="${img.id}" style="background:#d97706">لغو انتشار</button>`}${(isAdmin || isOwner) ? `<button class="delete-img-btn text-white px-2 py-1 rounded text-xs" data-id="${img.id}" style="background:#ef4444"><i class="fas fa-trash"></i></button>` : ''}</div></div>`;
    });
    $container.html(html);
    
    $('.share-image-btn').click(async function() {
        const imgName = $(this).data('name');
        const imgDesc = $(this).data('desc');
        const imgUrl = $(this).data('full-img');
        const siteUrl = 'www.esalatcar.ir';
        let shareText = `📸 تصویر خودرو: ${imgName}\n`;
        if (imgDesc) shareText += `📝 توضیحات: ${imgDesc}\n`;
        shareText += `——————————\n🌐 ${siteUrl}`;
        
        if (navigator.share) {
            try {
                const response = await fetch(imgUrl);
                const blob = await response.blob();
                const file = new File([blob], 'image.jpg', { type: blob.type });
                const shareData = {
                    title: 'تصویر خودرو - اصالت خودرو',
                    text: shareText,
                    files: [file]
                };
                if (navigator.canShare && navigator.canShare(shareData)) {
                    await navigator.share(shareData);
                } else {
                    await navigator.share({
                        title: 'تصویر خودرو - اصالت خودرو',
                        text: shareText
                    });
                }
            } catch (err) {
                console.log('Share error:', err);
                copyToClipboard(shareText + '\n🔗 لینک تصویر: ' + imgUrl);
            }
        } else {
            copyToClipboard(shareText + '\n🔗 لینک تصویر: ' + imgUrl);
            showToast('مرورگر شما از اشتراک گذاری پشتیبانی نمی‌کند. متن و لینک کپی شد.');
        }
    });
    
    $('.delete-img-btn').click(function() {
        if (confirm('حذف تصویر؟')) {
            $.post('api.php', { action: 'deleteImage', id: $(this).data('id') }, function(res) {
                if (res.success) { showToast('حذف شد'); loadGallery(); loadGroups(); }
                else showToast(res.message, true);
            }, 'json');
        }
    });
    $('.publish-image-btn,.unpublish-image-btn').click(function() {
        const button = $(this);
        $.post('api.php', { action: 'updateImageVisibility', id: button.data('id'), is_public: button.hasClass('publish-image-btn') ? 1 : 0 }, function(res) {
            if (res.success) { showToast('وضعیت انتشار به‌روزرسانی شد'); loadGallery(); }
            else showToast(res.message || 'خطا در تغییر وضعیت', true);
        }, 'json');
    });
    $('.gallery-img').click(function() { $('#fullscreenImg').attr('src', $(this).data('full')); openModal('fullscreenModal'); });
}

function uploadImage() {
    const file = $('#imgFile')[0].files[0];
    if (!file) {
        showToast('لطفاً تصویر را انتخاب کنید', true);
        return;
    }
    
    const vehicleName = $('#imgCarName').val().trim();
    if (!vehicleName) {
        showToast('لطفاً نام خودرو را وارد کنید', true);
        return;
    }
    
    const saveBtn = $('#saveImageBtn');
    const originalText = saveBtn.html();
    
    saveBtn.html('<i class="fas fa-spinner fa-pulse"></i> در حال آپلود...').prop('disabled', true);
    
    const formData = new FormData();
    formData.append('action', 'uploadImage');
    formData.append('vehicle_name', vehicleName);
    formData.append('description', $('#imgDesc').val());
    formData.append('image', file);
    
    $.ajax({
        url: 'api.php',
        type: 'POST',
        data: formData,
        processData: false,
        contentType: false,
        success: function(res) {
            saveBtn.html(originalText).prop('disabled', false);
            if (res.success) {
                showToast('تصویر ذخیره شد');
                $('#imgCarName,#imgDesc,#imgFile').val('');
                $('#imgPreview').html('');
                closeModal('imageUploadModal');
                loadGroups();
            } else {
                showToast(res.message, true);
            }
        },
        error: function() {
            saveBtn.html(originalText).prop('disabled', false);
            showToast('خطا در ارتباط با سرور', true);
        }
    });
}

let allUsersList = [];

function loadUsers() {
    if (!isAdmin) return;
    $.get('api.php', { action: 'getUsers' }, function(res) {
        if (res.success) {
            allUsersList = res.data;
            renderUsers(allUsersList);
        }
    }, 'json');
}

function renderUsers(users) {
    const $container = $('#usersListContainer');
    if (!users.length) {
        $container.html('<div class="text-center py-3 text-gray-400">کاربری یافت نشد</div>');
        return;
    }
    let html = '';
    users.forEach(u => {
        const displayName = u.name || u.username;
        const registerDate = convertToJalali(u.created_at);
        let remainingText = '';
        if (u.role === 'admin') {
            remainingText = 'نامحدود';
        } else if (u.remaining_days === -1) {
            remainingText = 'نامحدود';
        } else if (u.remaining_days === 0) {
            remainingText = 'منقضی شده';
        } else {
            remainingText = u.remaining_days + ' روز باقی مانده';
        }
        html += `<div class="rounded-lg p-3 flex justify-between items-center bg-gray-800 flex-wrap gap-2">
                    <div>
                        <div style="font-size: 18px;" class="font-medium text-white">${escapeHtml(displayName)}</div>
                        <div class="text-md text-gray-200">${escapeHtml(u.username)}</div>
                        <div class="text-sm text-gray-200 mt-1">${u.role} • ${u.is_active ? 'فعال' : 'غیرفعال'}</div>
                        <div class="text-sm text-gray-200 mt-1">${remainingText}</div>
                        <div class="text-sm text-gray-200 mt-1">تاریخ عضویت: ${registerDate}</div>
                    </div>
                    <div class="flex gap-2 flex-wrap">
                        ${u.role !== 'admin' ? `<button class="reset-pass-btn text-white px-2 py-1 rounded text-xs" data-id="${u.id}" data-username="${u.username}" style="background:#f59e0b"><i class="fas fa-key"></i> ریست</button>` : ''}
                        <button class="toggle-user-btn text-white px-2 py-1 rounded text-xs" data-id="${u.id}" data-status="${u.is_active}" style="background: <?php echo $primaryColor; ?>">${u.is_active ? 'غیرفعال' : 'فعال'}</button>
                        ${u.role !== 'admin' ? `<button class="delete-user-btn text-white px-2 py-1 rounded text-xs" data-id="${u.id}" data-name="${escapeHtml(displayName)}" style="background:#ef4444"><i class="fas fa-trash"></i> حذف</button>` : ''}
                    </div>
                </div>`;
    });
    $container.html(html);
    
    $('.reset-pass-btn').click(function() {
        const newPass = prompt('رمز جدید ۴ رقمی:', '1234');
        if (newPass && newPass.length === 4) {
            $.post('api.php', { action: 'resetUserPassword', id: $(this).data('id'), password: newPass }, function(res) {
                if (res.success) { showToast('رمز تغییر کرد'); loadUsers(); }
                else showToast(res.message, true);
            }, 'json');
        } else if (newPass) showToast('رمز باید ۴ رقم باشد', true);
    });
    
    $('.toggle-user-btn').click(function() {
        $.post('api.php', { action: 'toggleUser', id: $(this).data('id'), status: $(this).data('status') == 1 ? 0 : 1 }, function(res) {
            if (res.success) loadUsers();
        }, 'json');
    });
    
    $('.delete-user-btn').click(function() {
        const userId = $(this).data('id');
        const userName = $(this).data('name');
        if (confirm(`آیا از حذف کاربر "${userName}" اطمینان دارید؟`)) {
            $.post('api.php', { action: 'deleteUser', id: userId }, function(res) {
                if (res.success) {
                    showToast('کاربر با موفقیت حذف شد');
                    loadUsers();
                    loadGroups();
                } else {
                    showToast(res.message || 'خطا در حذف کاربر', true);
                }
            }, 'json');
        }
    });
}

function filterUsers() {
    const searchTerm = $('#searchUserInput').val().toLowerCase();
    if (!searchTerm) {
        renderUsers(allUsersList);
        return;
    }
    const filtered = allUsersList.filter(user => {
        const name = (user.name || '').toLowerCase();
        const username = user.username.toLowerCase();
        const role = user.role.toLowerCase();
        return name.includes(searchTerm) || username.includes(searchTerm) || role.includes(searchTerm);
    });
    renderUsers(filtered);
}

function addUser() {
    const mobile = $('#newUserMobile').val().trim();
    const name = $('#newUserName').val().trim();
    const pass = $('#newUserPass').val().trim();
    if (!mobile.match(/^09[0-9]{9}$/)) { showToast('شماره موبایل نامعتبر', true); return; }
    if (pass.length !== 4) { showToast('رمز باید ۴ رقم باشد', true); return; }
    $.post('api.php', { action: 'addUser', username: mobile, name: name, password: pass }, function(res) {
        if (res.success) {
            showToast('کاربر اضافه شد');
            $('#newUserMobile,#newUserName,#newUserPass').val('');
            loadUsers();
        } else showToast(res.message, true);
    }, 'json');
}

function loadReceipts() {
    if (!isAdmin) return;
    $.get('api.php', { action: 'getReceipts' }, function(res) {
        if (res.success) renderReceipts(res.data);
    }, 'json');
}

function loadWalletCharges() {
    if (!isAdmin) return;
    $.get('api.php', { action: 'get_wallet_charges' }, function(res) {
        if (!res.success) return showToast(res.message || 'خطا در دریافت درخواست‌های کیف پول', true);
        const requests = res.data || [];
        $('#walletChargesBadge').toggleClass('hidden', requests.length === 0);
        if (!requests.length) { $('#walletChargesList').html('<div class="text-center py-6 text-gray-400">درخواست تأییدنشده‌ای وجود ندارد</div>'); return; }
        const html = requests.map(item => `<div class="rounded-lg border p-4 flex flex-wrap items-center gap-3" data-id="${item.id}"><div class="flex-1"><div class="font-semibold">${escapeHtml(item.username || 'کاربر')}</div><div class="text-sm">${Number(item.amount).toLocaleString()} تومان</div><div class="text-xs text-gray-500">${escapeHtml(item.created_at)}</div></div><img src="${item.receipt || ''}" class="w-16 h-16 object-cover rounded cursor-pointer wallet-charge-receipt" data-full="${item.receipt || ''}"><button class="approve-wallet-charge text-white px-3 py-2 rounded text-sm" data-id="${item.id}" style="background:#16a34a">تأیید شارژ</button></div>`).join('');
        $('#walletChargesList').html(html);
        $('.wallet-charge-receipt').click(function() { $('#fullscreenImg').attr('src', $(this).data('full')); openModal('fullscreenModal'); });
        $('.approve-wallet-charge').click(function() {
            const button = $(this);
            $.post('api.php', { action: 'approve_wallet_charge', id: button.data('id') }, function(result) {
                if (result.success) { showToast(result.message); loadWalletCharges(); }
                else showToast(result.message || 'خطا در تأیید شارژ', true);
            }, 'json');
        });
    }, 'json');
}

function renderReceipts(receipts) {
    const $container = $('#receiptsListContainer');
    if (!receipts.length) { $container.html('<div class="text-center py-6 text-gray-400">هیچ رسیدی وجود ندارد</div>'); return; }
    let html = '';
    receipts.forEach(r => {
        const isViewed = r.is_viewed == 1;
        html += `<div class="bg-gray-50 rounded-lg p-4 receipt-item" data-id="${r.id}"><div class="flex justify-between flex-wrap gap-3"><div><div class="font-medium">${escapeHtml(r.user_mobile)}</div><div class="text-sm">${Number(r.amount).toLocaleString()} تومان</div><div class="text-xs text-gray-400">${r.date}</div><div class="text-xs mt-1"><span class="px-2 py-0.5 rounded-full ${r.status === 'approved' ? 'bg-green-100 text-green-700' : (r.status === 'rejected' ? 'bg-red-100 text-red-700' : 'bg-yellow-100 text-yellow-700')}">${r.status === 'approved' ? 'تأیید شده' : (r.status === 'rejected' ? 'رد شده' : 'در انتظار')}</span></div></div><img src="${r.receipt}" class="w-20 h-20 object-cover rounded cursor-pointer receipt-img" data-full="${r.receipt}"></div><div class="flex gap-2 mt-3 flex-wrap"><input type="number" id="days_${r.id}" placeholder="روز" class="w-28 px-2 py-1 rounded bg-white border text-sm"><button class="extend-receipt-btn text-white px-3 py-1 rounded text-xs" data-id="${r.id}" style="background: <?php echo $primaryColor; ?>"><i class="fas fa-clock"></i> تمدید</button><button class="delete-receipt-btn text-white px-3 py-1 rounded text-xs" data-id="${r.id}" style="background:#ef4444"><i class="fas fa-trash"></i> حذف</button>${!isViewed ? `<button class="mark-viewed-btn text-white px-3 py-1 rounded text-xs" data-id="${r.id}" style="background:#6b7280"><i class="fas fa-check"></i> مشاهده شد</button>` : ''}</div></div>`;
    });
    $container.html(html);
    
    $('.receipt-img').click(function() { 
        $('#fullscreenImg').attr('src', $(this).data('full')); 
        openModal('fullscreenModal'); 
    });
    
    $('.extend-receipt-btn').click(function() {
        const id = $(this).data('id');
        const days = $(`#days_${id}`).val();
        if (days && days > 0) {
            $.post('api.php', { 
                action: 'approve_receipt',
                receipt_id: id, 
                days: days 
            }, function(res) {
                if (res.status === 'success') {
                    showToast(res.message);
                    $(`.receipt-item[data-id="${id}"]`).fadeOut(300, function() { 
                        $(this).remove(); 
                    });
                    if ($('#receiptsListContainer .receipt-item').length === 0) {
                        $('#receiptsListContainer').html('<div class="text-center py-6 text-gray-400">هیچ رسیدی وجود ندارد</div>');
                    }
                    updateReceiptsBadge();
                } else {
                    showToast(res.message, true);
                }
            }, 'json');
        } else {
            showToast('تعداد روز معتبر وارد کنید', true);
        }
    });
    $('.delete-receipt-btn').click(function() {
        if (confirm('حذف رسید؟')) {
            const id = $(this).data('id');
            $.post('api.php', { action: 'deleteReceipt', id: id }, function(res) {
                if (res.success) {
                    showToast('رسید حذف شد');
                    $(`.receipt-item[data-id="${id}"]`).fadeOut(300, function() { $(this).remove(); });
                    if ($('#receiptsListContainer .receipt-item').length === 0) $('#receiptsListContainer').html('<div class="text-center py-6 text-gray-400">هیچ رسیدی وجود ندارد</div>');
                    updateReceiptsBadge();
                } else showToast(res.message, true);
            }, 'json');
        }
    });
    $('.mark-viewed-btn').click(function() {
        const id = $(this).data('id');
        const $btn = $(this);
        $.post('api.php', { action: 'markReceiptViewed', receipt_id: id }, function(res) {
            if (res.success) { $btn.fadeOut(300, function() { $(this).remove(); }); updateReceiptsBadge(); }
        }, 'json');
    });
}

function submitReceipt() {
    const submitBtn = $('#submitReceiptBtn');
    const originalText = submitBtn.html();
    
    submitBtn.html('<i class="fas fa-spinner fa-pulse"></i> در حال ارسال...').prop('disabled', true);
    
    const formData = new FormData();
    formData.append('action', 'submitReceipt');
    formData.append('receipt', $('#receiptImage')[0].files[0]);
    
    $.ajax({
        url: 'api.php',
        type: 'POST',
        data: formData,
        processData: false,
        contentType: false,
        success: function(res) {
            submitBtn.html(originalText).prop('disabled', false);
            if (res.success) {
                showToast('رسید ارسال شد');
                closeModal('sendReceiptModal');
                $('#receiptImage').val('');
                $('#receiptImagePreview').html('');
            } else {
                showToast(res.message, true);
            }
        },
        error: function() {
            submitBtn.html(originalText).prop('disabled', false);
            showToast('خطا در ارتباط با سرور', true);
        }
    });
}

function loadTickets(isAdminView = false) {
    $.get('api.php', { action: 'getTickets', admin_view: isAdminView ? 1 : 0 }, function(res) {
        if (res.success) { allTickets = res.data; renderTickets(allTickets, isAdminView); }
    }, 'json');
}

function renderTickets(tickets, isAdminView) {
    const $container = $('#ticketsListContainer');
    if (!tickets.length) {
        $container.html('<div class="text-center py-6 text-gray-400">هیچ تیکتی وجود ندارد</div>');
        return;
    }
    let html = '';
    tickets.forEach(t => {
        const jalaliDate = convertToJalali(t.date);
        html += `<div class="bg-gray-50 rounded-lg p-3" data-ticket-id="${t.id}">
                    <div class="flex justify-between items-start flex-wrap gap-2">
                        <div>
                            <div class="font-semibold">${escapeHtml(t.title)}</div>
                            <div class="text-sm text-gray-500 mt-1">${escapeHtml(t.description.substring(0, 100))}...</div>
                            <div class="text-xs text-gray-400 mt-1">${jalaliDate}</div>
                        </div>
                        <div class="flex gap-2">
                            <button class="view-ticket-btn text-white px-3 py-1 rounded text-xs" data-id="${t.id}" style="background: <?php echo $primaryColor; ?>"><i class="fas fa-eye"></i> مشاهده</button>
                            <button class="delete-ticket-btn text-white px-3 py-1 rounded text-xs" data-id="${t.id}" style="background:#ef4444"><i class="fas fa-trash"></i> حذف</button>
                        </div>
                    </div>
                </div>`;
    });
    $container.html(html);
    
    $('.view-ticket-btn').off('click').on('click', function() {
        const id = $(this).data('id');
        $.get('api.php', { action: 'getTicket', id: id }, function(res) {
            if (res.success) {
                const ticket = res.data;
                let repliesHtml = '<div class="space-y-2">';
                if (ticket.replies && ticket.replies.length) {
                    ticket.replies.forEach(r => { 
                        repliesHtml += `<div class="bg-gray-100 p-2 rounded"><strong>${escapeHtml(r.userName)}</strong><br><span class="text-sm">${escapeHtml(r.text)}</span><br><span class="text-[10px] text-gray-400">${convertToJalali(r.date)}</span></div>`; 
                    });
                } else {
                    repliesHtml += '<div class="text-gray-400 text-sm">هنوز پاسخی داده نشده</div>';
                }
                repliesHtml += '</div>';
                $('#ticketInfoPreview').html(`<strong>${escapeHtml(ticket.title)}</strong><br>${escapeHtml(ticket.description)}`);
                $('#repliesContainer').html(repliesHtml);
                currentReplyTicketId = ticket.id;
                $('#replyText').val('');
                openModal('replyTicketModal');
                if (isAdminView) {
                    $.post('api.php', { action: 'markTicketAsRead', id: id });
                }
            }
        }, 'json');
    });
    
    $('.delete-ticket-btn').off('click').on('click', function() {
        const id = $(this).data('id');
        if (confirm('آیا از حذف این تیکت اطمینان دارید؟')) {
            $.post('api.php', { action: 'deleteTicket', id: id }, function(res) {
                if (res.success) {
                    showToast('تیکت با موفقیت حذف شد');
                    if (isAdminView) {
                        loadTickets(true);
                    } else {
                        loadTickets(false);
                    }
                } else {
                    showToast(res.message, true);
                }
            }, 'json');
        }
    });
} 

function submitTicket() {
    const title = $('#ticketTitle').val().trim();
    const desc = $('#ticketDesc').val().trim();
    
    if (!title || !desc) {
        showToast('عنوان و شرح تیکت الزامی است', true);
        return;
    }
    
    const submitBtn = $('#submitTicketBtn');
    const originalText = submitBtn.html();
    
    submitBtn.html('<i class="fas fa-spinner fa-pulse"></i> در حال ارسال...').prop('disabled', true);
    
    $.post('api.php', { 
        action: 'submitTicket', 
        title: title, 
        description: desc 
    }, function(res) {
        submitBtn.html(originalText).prop('disabled', false);
        if (res.success) {
            showToast('تیکت ارسال شد');
            closeModal('newTicketModal');
            $('#ticketTitle,#ticketDesc').val('');
            loadTickets(false);
        } else {
            showToast(res.message, true);
        }
    }, 'json');
}

function sendReply() {
    const reply = $('#replyText').val().trim();
    if (!reply) { showToast('متن پاسخ را وارد کنید', true); return; }
    $.post('api.php', { action: 'replyTicket', id: currentReplyTicketId, reply: reply }, function(res) {
        if (res.success) {
            showToast('پاسخ ارسال شد');
            closeModal('replyTicketModal');
            if (isAdmin) loadTickets(true);
            else loadTickets(false);
        } else showToast(res.message, true);
    }, 'json');
}

function loadAdmins() {
    if (!isAdmin) return;
    $.get('api.php', { action: 'getAdmins' }, function(res) {
        if (res.success) renderAdmins(res.data);
    }, 'json');
}

function renderAdmins(admins) {
    const $container = $('#adminsListContainer');
    if (!admins.length) { $container.html('<div class="text-center py-3 text-gray-400">ادمینی یافت نشد</div>'); return; }
    let html = '';
    admins.forEach(a => {
        const isCurrentAdmin = (a.username === currentUserMobile);
        const isMainAdmin = (a.username === 'admin');
        html += `<div class="rounded-lg p-3 flex justify-between items-center bg-gray-50 flex-wrap gap-2"><div><div class="font-medium">${escapeHtml(a.username)}</div><div class="text-xs text-gray-500">${a.is_active ? 'فعال' : 'غیرفعال'} • تاریخ عضویت: ${a.created_at}</div></div><div class="flex gap-2 flex-wrap">`;
        if (!isMainAdmin && isSuperAdmin && a.username !== currentUserMobile) {
            html += `<button class="toggle-admin-btn text-white px-2 py-1 rounded text-xs" data-id="${a.id}" data-status="${a.is_active}" style="background: <?php echo $primaryColor; ?>">${a.is_active ? 'غیرفعال' : 'فعال'}</button>`;
            html += `<button class="delete-admin-btn text-white px-2 py-1 rounded text-xs" data-id="${a.id}" style="background:#ef4444"><i class="fas fa-trash"></i> حذف</button>`;
        } else if (isMainAdmin && isSuperAdmin) {
            html += `<span class="text-xs text-gray-400 px-2 py-1">ادمین اصلی</span>`;
        }
        html += `</div></div>`;
    });
    $container.html(html);
    
    $('.toggle-admin-btn').click(function() {
        $.post('api.php', { action: 'toggleAdminStatus', id: $(this).data('id'), status: $(this).data('status') == 1 ? 0 : 1 }, function(res) {
            if (res.success) { showToast('وضعیت ادمین تغییر کرد'); loadAdmins(); }
            else showToast(res.message, true);
        }, 'json');
    });
    
    $('.delete-admin-btn').click(function() {
        if (confirm('حذف ادمین؟')) {
            $.post('api.php', { action: 'deleteAdmin', id: $(this).data('id') }, function(res) {
                if (res.success) { showToast('ادمین حذف شد'); loadAdmins(); }
                else showToast(res.message, true);
            }, 'json');
        }
    });
}

function addAdmin() {
    const username = $('#newAdminUsername').val().trim();
    const password = $('#newAdminPass').val().trim();
    if (!username) { showToast('نام کاربری ادمین الزامی است', true); return; }
    if (password.length < 4) { showToast('رمز عبور باید حداقل ۴ کاراکتر باشد', true); return; }
    $.post('api.php', { action: 'addAdmin', username: username, password: password }, function(res) {
        if (res.success) {
            showToast('ادمین جدید اضافه شد');
            $('#newAdminUsername,#newAdminPass').val('');
            loadAdmins();
        } else showToast(res.message, true);
    }, 'json');
}

function uploadVideo() {
    const file = $('#videoFileInput')[0].files[0];
    if (!file) { showToast('لطفاً فایل ویدئو را انتخاب کنید', true); return; }
    const formData = new FormData();
    formData.append('action', 'uploadVideo');
    formData.append('video', file);
    $.ajax({
        url: 'api.php', type: 'POST', data: formData, processData: false, contentType: false,
        success: function(res) {
            if (res.success) {
                showToast('ویدئو با موفقیت آپلود شد');
                setTimeout(() => location.reload(), 1500);
            } else showToast(res.message, true);
        }, error: () => showToast('خطا در آپلود ویدئو', true)
    });
}

function deleteVideo() {
    if (confirm('آیا از حذف ویدئوی دمو اطمینان دارید؟')) {
        $.post('api.php', { action: 'deleteVideo' }, function(res) {
            if (res.success) {
                showToast('ویدئو حذف شد');
                location.reload();
            } else showToast(res.message, true);
        }, 'json');
    }
}

function previewVideoFile() {
    const file = $('#videoFileInput')[0].files[0];
    if (file) {
        const url = URL.createObjectURL(file);
        $('#videoPreview video').attr('src', url);
        $('#videoPreview').removeClass('hidden');
    } else {
        $('#videoPreview').addClass('hidden');
    }
}

function savePrices() { $.post('api.php', { action: 'savePrices', monthly: $('#monthlyPriceInput').val(), app_price: $('#appPriceInput').val() }, function(res) { if (res.success) { showToast('قیمت‌ها ذخیره شد'); closeModal('priceModal'); location.reload(); } else showToast(res.message, true); }, 'json'); }
function saveCardSettings() { $.post('api.php', { action: 'saveCardSettings', card_number: $('#cardNumberSetting').val(), card_owner: $('#cardOwnerSetting').val() }, function(res) { if (res.success) { showToast('تنظیمات کارت ذخیره شد'); location.reload(); } else showToast(res.message, true); }, 'json'); }
function saveAppearance() { 
    $.post('api.php', { 
        action: 'saveAppearance', 
        primary_color: $('#primaryColorCustom').val(), 
        body_bg_color: $('#bodyBgCustom').val(),
        card_bg_color: $('#cardBgCustom').val(), 
        card_text_color: $('#cardTextCustom').val(), 
        font_size: $('#fontSizeCustom').val() 
    }, function(res) { 
        if (res.success) { 
            showToast('تنظیمات ظاهری ذخیره شد'); 
            location.reload(); 
        } else showToast(res.message, true); 
    }, 'json'); 
}
function saveGridSettings() { $.post('api.php', { action: 'saveGridSettings', grid_cols_mobile: $('#gridColsMobileCustom').val(), grid_cols_tablet: $('#gridColsTabletCustom').val(), grid_cols_desktop: $('#gridColsDesktopCustom').val() }, function(res) { if (res.success) { showToast('تنظیمات ستون‌بندی ذخیره شد'); location.reload(); } else showToast(res.message, true); }, 'json'); }
function saveIconColors() { $.post('api.php', { action: 'saveIconColors', icon_color: $('#iconColorCustom').val(), card_icon_color: $('#cardIconColorCustom').val() }, function(res) { if (res.success) { showToast('رنگ آیکون‌ها ذخیره شد'); location.reload(); } else showToast(res.message, true); }, 'json'); }
function saveSidebarSettings() { $.post('api.php', { action: 'saveSidebarSettings', sidebar_bg_color: $('#sidebarBgCustom').val(), sidebar_text_color: $('#sidebarTextCustom').val() }, function(res) { if (res.success) { showToast('تنظیمات سایدبار ذخیره شد'); location.reload(); } else showToast(res.message, true); }, 'json'); }
function saveVideoUrl() { $.post('api.php', { action: 'saveVideoUrl', url: $('#videoUrlSetting').val() }, function(res) { if (res.success) { showToast('لینک ویدئو ذخیره شد'); location.reload(); } else showToast(res.message, true); }, 'json'); }
function changeUserPassword() { const oldPass = $('#oldPasswordUser').val(), newPass = $('#newPasswordUser').val(), confirmPass = $('#confirmPasswordUser').val(); if (newPass.length !== 4) { $('#userPassMsg').text('رمز جدید باید ۴ رقم باشد'); return; } if (newPass !== confirmPass) { $('#userPassMsg').text('رمزها مطابقت ندارند'); return; } $.post('api.php', { action: 'changePassword', old_password: oldPass, new_password: newPass }, function(res) { if (res.success) { showToast('رمز تغییر کرد'); closeModal('changePasswordModal'); $('#oldPasswordUser,#newPasswordUser,#confirmPasswordUser').val(''); $('#userPassMsg').text(''); } else { $('#userPassMsg').text(res.message); } }, 'json'); }
function changeAdminPassword() { const oldPass = $('#adminOldPass').val(), newPass = $('#adminNewPass').val(), confirmPass = $('#adminConfirmPass').val(); if (newPass !== confirmPass) { $('#adminPassMsg').text('رمزها مطابقت ندارند'); return; } if (newPass.length < 4) { $('#adminPassMsg').text('رمز باید حداقل ۴ کاراکتر باشد'); return; } $.post('api.php', { action: 'changeAdminPassword', old_password: oldPass, new_password: newPass }, function(res) { if (res.success) { showToast('رمز مدیر تغییر کرد'); closeModal('customSettingsModal'); $('#adminPassMsg').text(''); } else { $('#adminPassMsg').text(res.message); } }, 'json'); }
function saveAbout() { $.post('api.php', { action: 'saveAboutUs', about_text: $('#aboutText').val() }, function(res) { if (res.success) { showToast('متن درباره ما ذخیره شد'); closeModal('aboutModal'); } else showToast(res.message, true); }, 'json'); }
function backup() { $.get('api.php', { action: 'backup' }, function(res) { if (res.success) { const dataStr = JSON.stringify(res.data, null, 2); const blob = new Blob([dataStr], { type: 'application/json' }); const url = URL.createObjectURL(blob); $('<a>').attr('href', url).attr('download', `backup_${Date.now()}.json`).appendTo('body')[0].click(); URL.revokeObjectURL(url); $('#backupMsg').html('<span class="text-green-500">پشتیبان گرفته شد</span>'); setTimeout(() => $('#backupMsg').html(''), 3000); } else showToast(res.message, true); }, 'json'); }
function restoreFromFile(file) { const reader = new FileReader(); reader.onload = function(e) { try { const backupData = JSON.parse(e.target.result); $('#backupMsg').html('<span class="text-yellow-500">در حال بازیابی...</span>'); $.ajax({ url: 'api.php', type: 'POST', data: JSON.stringify({ action: 'restore', data: backupData }), contentType: 'application/json', success: function(res) { if (res.success) { $('#backupMsg').html('<span class="text-green-500">بازیابی موفق. صفحه reload می‌شود...</span>'); setTimeout(() => location.reload(), 2000); } else { $('#backupMsg').html('<span class="text-red-500">خطا: ' + res.message + '</span>'); } }, error: () => $('#backupMsg').html('<span class="text-red-500">خطا در ارتباط با سرور</span>') }); } catch(err) { $('#backupMsg').html('<span class="text-red-500">فایل پشتیبان نامعتبر است</span>'); } }; reader.readAsText(file); }

function filterGroupCars() {
    const searchTerm = $('#groupSearch').val().toLowerCase();
    const $items = $('#groupCarsList .rounded-lg');
    $items.each(function() { $(this).toggle($(this).text().toLowerCase().includes(searchTerm)); });
}
function filterGallery() {
    const searchTerm = $('#gallerySearch').val().toLowerCase();
    const $items = $('#galleryContainer .rounded-lg');
    $items.each(function() { $(this).toggle($(this).text().toLowerCase().includes(searchTerm)); });
}
function filterTickets() {
    const searchTerm = $('#ticketsSearch').val().toLowerCase();
    const $items = $('#ticketsListContainer .rounded-lg');
    $items.each(function() { $(this).toggle($(this).text().toLowerCase().includes(searchTerm)); });
}

// ============================================================
// مدیریت دانستنی‌ها (فقط برای ادمین)
// ============================================================
function loadKnowledge() {
    if (!isAdmin) return;
    $.get('api.php', { action: 'get_knowledge_list', limit: 100 }, function(res) {
        if (res.success) {
            allKnowledge = res.data;
            renderKnowledge(allKnowledge);
            populateKnowledgeFilters(allKnowledge);
            $('#knowledgeCount').text(allKnowledge.length + ' مورد');
        } else {
            showToast(res.message || 'خطا در دریافت دانستنی‌ها', true);
        }
    }, 'json');
}

function renderKnowledge(knowledge) {
    const $container = $('#knowledgeListContainer');
    if (!knowledge.length) {
        $container.html('<div class="text-center py-6 text-gray-400">هیچ دانستنی ثبت نشده است</div>');
        return;
    }
    
    let html = '';
    knowledge.forEach((item, index) => {
        const createdAt = convertToJalali(item.created_at);
        const displayName = item.user_display_name || item.user_name || 'کاربر';
        const likeCount = item.like_count || 0;
        const viewCount = item.view_count || 0;
        
        html += `<div class="knowledge-item rounded-lg p-4 bg-gray-800 border border-gray-700 hover:border-<?php echo $primaryColor; ?> transition-all" data-id="${item.id}">
            <div class="flex justify-between items-start flex-wrap gap-2">
                <div class="flex-1">
                    <div class="flex items-center gap-2 flex-wrap">
                        <span class="px-2 py-0.5 text-xs rounded-full" style="background: <?php echo $primaryColor; ?>20; color: <?php echo $primaryColor; ?>;">${escapeHtml(item.category || 'عمومی')}</span>
                        ${item.status === 'approved' ? '<span class="text-green-400 text-xs">منتشر شده</span>' : '<span class="text-amber-300 text-xs">جدید · در انتظار انتشار</span>'}
                        <span class="text-xs text-gray-400">نویسنده: ${escapeHtml(displayName)}</span>
                        <span class="text-xs text-gray-400">${createdAt}</span>
                    </div>
                    <h4 class="font-semibold text-white text-lg mt-1">${escapeHtml(item.title)}</h4>
                    <p class="text-gray-300 text-sm mt-1 line-clamp-2">${escapeHtml(item.content.substring(0, 150))}${item.content.length > 150 ? '...' : ''}</p>
                    <div class="flex items-center gap-4 mt-2 text-xs text-gray-400">
                        <span><i class="fas fa-heart text-red-400"></i> ${likeCount}</span>
                        <span><i class="fas fa-eye"></i> ${viewCount}</span>
                        ${item.tags ? `<span><i class="fas fa-tags"></i> ${escapeHtml(item.tags)}</span>` : ''}
                    </div>
                </div>
                <div class="flex gap-2">
                    ${item.status === 'approved' ? `<button class="unpublish-knowledge-btn text-white px-3 py-1 rounded text-xs" data-id="${item.id}" style="background:#d97706">لغو انتشار</button>` : `<button class="publish-knowledge-btn text-white px-3 py-1 rounded text-xs" data-id="${item.id}" style="background:#16a34a">انتشار</button>`}
                    <button class="delete-knowledge-btn text-white px-3 py-1 rounded text-xs" data-id="${item.id}" data-title="${escapeHtml(item.title)}" style="background:#ef4444;">
                        <i class="fas fa-trash"></i> حذف
                    </button>
                </div>
            </div>
        </div>`;
    });
    $container.html(html);
    
    // در بخش renderKnowledge
    $('.delete-knowledge-btn').off('click').on('click', function() {
        const id = $(this).data('id');
        const title = $(this).data('title');
        if (confirm(`آیا از حذف دانستنی "${title}" اطمینان دارید؟`)) {
            // ============================================================
            // استفاده از POST به جای JSON
            // ============================================================
            $.post('api.php', { 
                action: 'delete_knowledge', 
                id: id 
            }, function(res) {
                if (res.success) {
                    showToast('✅ دانستنی با موفقیت حذف شد');
                    loadKnowledge();
                } else {
                    showToast(res.message || 'خطا در حذف', true);
                }
            }, 'json').fail(function() {
                showToast('خطا در ارتباط با سرور', true);
            });
        }
    });
    $('.publish-knowledge-btn,.unpublish-knowledge-btn').off('click').on('click', function() {
        const button = $(this);
        $.post('api.php', { action: 'update_knowledge_status', id: button.data('id'), status: button.hasClass('publish-knowledge-btn') ? 'approved' : 'pending' }, function(res) {
            if (res.success) { showToast('وضعیت انتشار به‌روزرسانی شد'); loadKnowledge(); }
            else showToast(res.message || 'خطا در تغییر وضعیت', true);
        }, 'json');
    });
}

function populateKnowledgeFilters(knowledge) {
    const categories = ['همه', ...new Set(knowledge.map(item => item.category).filter(Boolean))];
    const $select = $('#knowledgeFilterCategory');
    const currentVal = $select.val();
    $select.empty();
    categories.forEach(cat => {
        $select.append(`<option value="${cat}">${cat}</option>`);
    });
    if (currentVal && categories.includes(currentVal)) {
        $select.val(currentVal);
    }
}

function filterKnowledge() {
    const searchTerm = $('#knowledgeSearchInput').val().toLowerCase();
    const category = $('#knowledgeFilterCategory').val();
    
    let filtered = allKnowledge;
    
    if (category && category !== 'همه') {
        filtered = filtered.filter(item => item.category === category);
    }
    
    if (searchTerm) {
        filtered = filtered.filter(item => 
            (item.title || '').toLowerCase().includes(searchTerm) ||
            (item.content || '').toLowerCase().includes(searchTerm) ||
            (item.tags || '').toLowerCase().includes(searchTerm)
        );
    }
    
    renderKnowledge(filtered);
    $('#knowledgeCount').text(filtered.length + ' مورد');
}

$(document).ready(function() {
    loadGroups();
    updateReceiptsBadge();
    if (isAdmin) loadWalletCharges();
    checkUnreadTickets();
    setInterval(checkUnreadTickets, 30000);

    $('#floatingVideoBtn').click(function() {
        const videoPath = '<?php echo $demoVideoPath; ?>';
        const videoBase64 = '<?php echo $demoVideoBase64; ?>';
        const videoUrl = '<?php echo $introVideoUrl; ?>';
        if (videoPath) {
            $('#introVideoPlayer').attr('src', videoPath);
            openModal('videoModal');
        } else if (videoBase64) {
            $('#introVideoPlayer').attr('src', videoBase64);
            openModal('videoModal');
        } else if (videoUrl) {
            $('#introVideoPlayer').attr('src', videoUrl);
            openModal('videoModal');
        } else {
            showToast('ویدئویی ثبت نشده است. از بخش تنظیمات ویدئو اضافه کنید.', true);
        }
    });
    
    $('#menuBtn').click(() => { $('#mobileSidebar').removeClass('translate-x-full'); $('#overlay').removeClass('hidden'); });
    $('#closeSidebar, #overlay').click(() => { $('#mobileSidebar').addClass('translate-x-full'); $('#overlay').addClass('hidden'); });
    
    $('#carForm').submit(saveCar);
    $('#newCarBtn, #newCarBtnMobile').click(() => { editingCarId = null; $('#carFormTitle').text('ثبت خودرو جدید'); $('#carForm')[0].reset(); openModal('carFormModal'); });
    
    $('#addImageBtn').click(() => openModal('imageUploadModal'));
    $('#saveImageBtn').click(uploadImage);
    $('#imgFile').change(e => { if (e.target.files[0]) { const reader = new FileReader(); reader.onload = ev => $('#imgPreview').html(`<img src="${ev.target.result}" class="max-h-28 rounded">`); reader.readAsDataURL(e.target.files[0]); } });
    $('#receiptImage').change(e => { if (e.target.files[0]) { const reader = new FileReader(); reader.onload = ev => $('#receiptImagePreview').html(`<img src="${ev.target.result}" class="max-h-28 rounded">`); reader.readAsDataURL(e.target.files[0]); } });
    
    $('#videoFileInput').change(previewVideoFile);
    $('#uploadVideoBtn').click(uploadVideo);
    $('#deleteVideoBtn').click(deleteVideo);
    
    $('.sidebar-item, .sidebar-item-mobile').click(function() {
        const action = $(this).data('action');
        $('#mobileSidebar').addClass('translate-x-full');
        $('#overlay').addClass('hidden');
        switch(action) {
            case 'dashboard': window.scrollTo({ top: 0 }); break;
            case 'sendReceipt': openModal('sendReceiptModal'); break;
            case 'manageUsers': if (isAdmin) { loadUsers(); openModal('usersModal'); } break;
            case 'editSubs': if (isAdmin) openModal('priceModal'); break;
            case 'receipts': if (isAdmin) { loadReceipts(); openModal('receiptsModal'); } break;
            case 'walletCharges': if (isAdmin) { loadWalletCharges(); openModal('walletChargesModal'); } break;
            case 'backup': if (isAdmin) openModal('backupModal'); break;
            case 'customSettings': if (isAdmin) openModal('customSettingsModal'); break;
            case 'tickets': $('#ticketsModalTitle').text(isAdmin ? 'مدیریت تیکت‌ها' : 'تیکت‌های من'); loadTickets(isAdmin); openModal('ticketsModal'); break;
            case 'manageTickets': if (isAdmin) { $('#ticketsModalTitle').text('مدیریت تیکت‌ها'); loadTickets(true); openModal('ticketsModal'); } break;
            // ============================================================
            // مدیریت دانستنی‌ها (فقط برای ادمین)
            // ============================================================
            case 'manageKnowledge': 
                if (isAdmin) { 
                    loadKnowledge(); 
                    openModal('manageKnowledgeModal'); 
                } 
                break;
            // ============================================================
            case 'manageAdmins': if (isAdmin) { loadAdmins(); openModal('manageAdminsModal'); } break;
            case 'changePass': if (!isAdmin) openModal('changePasswordModal'); break;
            case 'support': openModal('supportModal'); break;
            case 'about': openModal('aboutModal'); break;
            case 'logout': if (confirm('خروج از حساب؟')) window.location.href = 'index.php?logout=1'; break;
        }
    });
    
    $('#submitReceiptBtn').click(submitReceipt);
    $('#addUserBtn').click(addUser);
    $('#savePricesBtn').click(savePrices);
    $('#saveCardBtn').click(saveCardSettings);
    $('#saveAppearanceBtn').click(saveAppearance);
    $('#saveGridBtn').click(saveGridSettings);
    $('#saveIconColorBtn').click(saveIconColors);
    $('#saveSidebarBtn').click(saveSidebarSettings);
    $('#saveVideoUrlBtn').click(saveVideoUrl);
    $('#saveUserPasswordBtn').click(changeUserPassword);
    $('#saveAdminPassBtn').click(changeAdminPassword);
    $('#saveAboutBtn').click(saveAbout);
    $('#backupBtn').click(backup);
    $('#newTicketBtn').click(() => openModal('newTicketModal'));
    $('#submitTicketBtn').click(submitTicket);
    $('#sendReplyBtn').click(sendReply);
    $('#addAdminBtn').click(addAdmin);
    
    // جستجوی کاربران
    $('#searchUserInput').on('input', function() {
        filterUsers();
    });
    
    // جستجو و فیلتر دانستنی‌ها
    $('#knowledgeSearchInput').on('input', filterKnowledge);
    $('#knowledgeFilterCategory').on('change', filterKnowledge);
    
    // ============================================================
    // جستجوی خودروهای تایید نشده
    // ============================================================
    $('#unverifiedSearchInput').on('input', filterUnverifiedCars);
    
    $('#restoreFile').change(function(e) {
        if (e.target.files && e.target.files[0] && confirm('آیا از بازیابی اطلاعات اطمینان دارید؟')) restoreFromFile(e.target.files[0]);
        $(this).val('');
    });
    
    $('.settings-tab-custom').click(function() {
        $('.settings-tab-custom').removeClass('active').css({ background: 'transparent', color: '#374151' });
        $(this).addClass('active').css({ background: '<?php echo $primaryColor; ?>', color: 'white' });
        $('.settings-tab-content').addClass('hidden');
        $(`#tab-${$(this).data('tab')}`).removeClass('hidden');
    });
    
    $('.color-preset').click(function() {
        $('#primaryColorCustom').val($(this).data('color'));
        $('#bodyBgCustom').val($(this).data('body') || '#f9fafb');
        $('#sidebarBgCustom').val($(this).data('sidebar') || $(this).data('color'));
        $('#sidebarTextCustom').val($(this).data('text') || '#ffffff');
    });
    
    $('.close-modal-btn').click(function() { const modal = $(this).closest('[id$="Modal"]'); if (modal.length) closeModal(modal.attr('id')); });
    $('#fullscreenModal').click(() => closeModal('fullscreenModal'));
    
    $('#closeVideoModal').click(() => { $('#introVideoPlayer')[0].pause(); $('#introVideoPlayer').attr('src', ''); closeModal('videoModal'); });
    
    $('#groupSearch').on('input', filterGroupCars);
    $('#gallerySearch').on('input', filterGallery);
    $('#ticketsSearch').on('input', filterTickets);
});
</script>
<script>
    console.log("%c================================", "color: #6d28d9");
console.log("%c   طراحی و اجرا توسط وب سرا   ", "color: #ff8c42; font-size: 14px; font-weight: bold");
console.log("%c        websera.ir        ", "color: #6d28d9; font-size: 12px");
console.log("%c================================", "color: #6d28d9");
</script>
<?php if (!$isAdmin): ?>
<div id="floatingVideoBtn" class="floating-video-btn">
    <i class="fas fa-play"></i> ویدیو دمو
</div>
<?php endif; ?>

</body>
</html>
