import 'package:flutter/widgets.dart';

/// Languages supported by the passenger app.
const supportedLanguageCodes = <String>['en', 'am'];

/// The language currently used by [tr]. Updated by AppSettings.
String currentLanguageCode = 'en';

/// Translates [key] into the active language. Missing keys fall back to
/// English so a new string can never crash the UI.
String tr(String key, [Map<String, String>? params]) {
  var value =
      _strings[currentLanguageCode]?[key] ?? _strings['en']![key] ?? key;
  if (params != null) {
    for (final entry in params.entries) {
      value = value.replaceAll('{${entry.key}}', entry.value);
    }
  }
  return value;
}

/// Locale used by MaterialApp. Amharic is `am`.
Locale localeFor(String code) => Locale(code);

const _strings = <String, Map<String, String>>{
  'en': {
    // Shared
    'appTitle': 'DiDa Passenger',
    'tagline': 'Tap. Ride. Done.',
    'back': 'Back',
    'cancel': 'Cancel',
    'delete': 'Delete',
    'save': 'Save changes',
    'saving': 'Saving...',
    'done': 'Done',
    'tryAgain': 'Try again',
    'refresh': 'Refresh',
    'close': 'Close',
    'errorGeneric': 'Something went wrong. Please try again.',
    'networkError': 'Check your connection and try again.',
    'sessionExpired': 'Your session expired. Please sign in again.',
    'optional': 'optional',
    'etb': 'ETB',
    'recently': 'Recently',
    'today': 'Today',
    'passenger': 'Passenger',
    'passengerUpper': 'PASSENGER',
    'appVersion': 'DiDa Passenger · 1.0.0',

    // Auth
    'createAccountSubtitle': 'Create your passenger account',
    'fullName': 'Full name',
    'email': 'Email',
    'password': 'Password',
    'phoneOptional': 'Phone (optional)',
    'createAccount': 'Create account',
    'signIn': 'Sign in',
    'alreadyHaveAccount': 'Already have an account? Sign in',
    'newToDida': 'New to DiDa? Create an account',
    'fieldRequired': 'This field is required',
    'invalidEmail': 'Enter a valid email address',
    'passwordTooShort': 'Password must be at least 6 characters',
    'invalidCredentials': 'Invalid email or password',
    'emailRegistered': 'This email is already registered',
    'noPasswordUseReset':
        'This account has no password set. Use "Forgot password" to create one.',
    'wrongCurrentPassword': 'Current password is incorrect',
    'forgotPassword': 'Forgot password?',
    'forgotPasswordSubtitle':
        'We will email you a code to reset your password',
    'newPasswordSubtitle': 'Choose a new password for your account',
    'register': 'Register',
    'verifyAndCreate': 'Verify and create account',
    'sendResetCode': 'Send reset code',
    'verifyCode': 'Verify code',
    'resetPassword': 'Reset password',
    'verifyCodeSubtitle': 'Enter the 6-digit code we emailed you',
    'verificationCode': 'Verification code',
    'invalidCode': 'Enter the 6-digit code from your email',
    'otpSentTo':
        'We sent a 6-digit code to {email}. Check your spam folder if it does not arrive.',
    'resetCodeSentTo':
        'If {email} is registered, a code is on its way. Check your spam folder.',
    'codeResentTo': 'A new code was sent to {email}.',
    'resendCode': 'Resend code',
    'resendCodeIn': 'Resend in {seconds}s',
    'changeEmail': 'Use a different email',
    'backToSignIn': 'Back to sign in',
    'codeVerified': 'Code verified. Choose a new password.',
    'passwordResetDone':
        'Password updated. Sign in with your new password.',
    'codeExpired': 'The code expired. Request a new one.',
    'tooManyOtpAttempts':
        'Too many incorrect attempts. Request a new code.',
    'nfcSettingsFailed':
        'Could not open NFC settings. Open Settings > NFC and turn it on.',

    // Navigation
    'home': 'Home',
    'trips': 'Trips',
    'cards': 'Cards',
    'profile': 'Profile',
    'pay': 'Pay',

    // Home
    'notifications': 'Notifications',
    'addYourCard': 'Add your card',
    'spentToday': '{amount} ETB spent today',
    'noSpendToday': 'No spend today',
    'topUp': 'Top up',
    'addCard': 'Add card',
    'payPhone': 'Pay phone',
    'recentTrips': 'Recent trips',
    'viewAll': 'View all',
    'noTripsYet': 'No trips yet',
    'ridesShowHere': 'Your rides will show up here.',
    'trip': 'Trip',
    'notificationSettings': 'Notification settings',

    // Trips
    'rideActivity': 'Your ride activity',
    'monthly': 'Monthly',
    'weekly': 'Weekly',
    'daily': 'Daily',
    'totalSpent': 'Total spent',
    'averageFare': 'Average fare',
    'allTrips': 'All trips',
    'noTripsInRange': 'No trips in this range',
    'switchRange': 'Switch the range or take a ride to see it here.',

    // Cards
    'myCards': 'My cards',
    'tapCardToPay': 'Tap a card on the driver reader to pay',
    'noCardsYet': 'No cards yet',
    'addNfcCard': 'Add an NFC card to pay for your trips without typing.',

    // Profile
    'profileSubtitle': 'Account and preferences',
    'editProfile': 'Edit profile',
    'editProfileSubtitle': 'Update your name, email, and phone',
    'changePassword': 'Change password',
    'setPassword': 'Set password',
    'changePasswordSubtitle': 'Keep your account secure',
    'deleteAccount': 'Delete account',
    'deleteAccountSubtitle': 'Permanently remove your data',
    'security': 'Security',
    'securitySubtitle': 'Biometric lock and password',
    'privacyPolicy': 'Privacy policy',
    'privacySubtitle': 'How DiDa handles your data',
    'helpSupport': 'Help & support',
    'helpSubtitle': 'We are here to help',
    'about': 'About',
    'aboutSubtitle': 'App information and legal',
    'language': 'Language',
    'languageSubtitle': 'Choose the language for the whole app',
    'account': 'Account',
    'preferences': 'Preferences',
    'more': 'More',
    'logOut': 'Log out',
    'logOutConfirm': 'Are you sure you want to log out?',

    // Top up
    'topUpTitle': 'Top up',
    'addMoneyToWallet': 'Add money to your wallet',
    'amount': 'Amount',
    'enterAmount': 'Enter a valid amount',
    'topUpRange': 'Enter an amount between {min} and {max} ETB',
    'paymentCancelled': 'Payment cancelled',
    'paymentFailed': 'Payment failed. Please try again.',
    'paymentPending':
        'Payment is still pending. Your balance will update once Chapa confirms it.',
    'topUpSuccess': 'Top-up successful',
    'secureCheckout': 'Secure checkout',
    'paymentPageError':
        'Could not load the payment page. Check your connection and try again.',
    'paymentCancelTitle': 'Cancel payment?',
    'paymentCancelBody':
        'If you leave now, Chapa may still complete the payment. Check your balance before trying again.',
    'continuePayment': 'Continue payment',
    'leavePayment': 'Leave',
    'backToTopUp': 'Back to top-up',

    // NFC card scan
    'nfcTurnedOff': 'NFC is turned off',
    'turnOnNfcToPay': 'Turn on NFC to pay with your phone.',
    'notNow': 'Not now',
    'openSettings': 'Open settings',
    'phonePayNeedsNfc': 'Phone payments need an Android phone with NFC.',
    'cardAddedToCards': 'Card added to My Cards',
    'turnOnNfcToScan':
        'Turn on NFC to scan a card. You can also enter the print number manually.',
    'enterManually': 'Enter manually',
    'noCardDetected':
        'No card detected. Hold the card against the back of your phone and try again.',
    'nfcStartFailed':
        'Could not start the NFC reader. Check that NFC is on and try again.',
    'tagReadFailed': 'This tag could not be read. Try another card.',
    'cardAddFailed':
        'Could not add this card. Check your connection and try again.',
    'enterCardId': 'Enter the print number printed on the card.',
    'linkNfcCard': 'Link an NFC transit card',
    'cardAdded': 'Card added',
    'nowInMyCards': 'It is now in My Cards.',
    'nfcUnsupportedManual':
        'NFC is not available on this phone. Enter the print number printed on the card.',
    'cardIdFallback':
        'Enter the print number printed on the card. This is the fallback when scanning is not possible.',
    'cardDetails': 'Card details',
    'cardId': 'Card ID',
    'printNumber': 'Print number',
    'printNumberHelp':
        'This is the number printed on the card when the admin registered it.',
    'nicknameOptional': 'Nickname (optional)',
    'addingCard': 'Adding card...',
    'scanCardInstead': 'Scan card instead',
    'holdCardBack': 'Hold your card to the back of your phone',
    'readingCard': 'Reading card...',
    'keepCardStill': 'Keep the card still until it is read.',
    'nfcOffScanOrManual':
        'NFC is turned off. Turn it on to scan, or enter the print number manually.',
    'openNfcSettings': 'Open NFC settings',
    'enterIdManually': 'Enter print number manually',

    // Phone pay
    'refreshPassFailed': 'Could not refresh the pass. Tap to try again.',
    'startPhonePayFailed':
        'Could not start phone payment. Check your connection.',
    'passExpired': 'This pass expired. Tap to create a new one.',
    'payWithPhone': 'Pay with phone',
    'oneTapNfc': 'One-tap NFC fare payment',
    'holdPhoneNearDriver': "Hold your phone near the driver's phone",
    'keepScreenOpen':
        'Keep this screen open until the driver confirms your fare.',
    'passActive': 'PASS ACTIVE',
    'retryRefresh': 'Retry refresh',
    'passInfo':
        'This pass can be used once. It refreshes automatically while this screen is open. If the driver cannot read it, move your phone slowly over the back of the reader.',
    'passNotActive': 'Pass not active',
    'createNewPassToPay': 'Create a new pass to pay.',
    'createNewPass': 'Create a new pass',

    // Onboarding
    'stepOf': 'Step {current} of {total}',
    'onboarding1Title': 'Tap. Ride.\nDone.',
    'onboarding1Body':
        'Pay your bus fare with your phone or DiDa card. No cash. No queues.',
    'onboarding2Title': 'Top up in\nseconds.',
    'onboarding2Body':
        'Add money instantly and keep your balance ready for every trip.',
    'onboarding3Title': 'Every trip,\ntracked.',
    'onboarding3Body':
        'See your fares, routes, and spending — all in one place.',
    'skip': 'Skip',
    'getStarted': 'Get started',
    'next': 'Next',

    // Edit profile
    'personalInfo': 'Personal information',
    'editProfileHint': 'Your email is used to sign in to DiDa.',
    'profileUpdated': 'Profile updated',
    'phoneHint': '+251 9XX XXX XXX',

    // Change password
    'currentPassword': 'Current password',
    'newPassword': 'New password',
    'confirmNewPassword': 'Confirm new password',
    'passwordChanged': 'Password changed',
    'passwordNotSet':
        'This account does not have a password yet. Set one to also sign in with email.',
    'passwordsDoNotMatch': 'Passwords do not match',
    'currentPasswordRequired': 'Enter your current password',

    // Delete account
    'deleteAccountTitle': 'Delete account?',
    'deleteAccountBody':
        'This permanently deletes your profile, wallet, trips, tickets, complaints, and notifications. NFC cards linked to your account are deactivated. This cannot be undone.',
    'typeDelete': 'Type DELETE to confirm',
    'deleteMismatch': 'Type DELETE exactly to confirm',
    'deleting': 'Deleting...',
    'accountDeleted': 'Your account has been deleted.',

    // Notification settings
    'notificationsSubtitle': 'Choose what you want to hear about',
    'pushNotifications': 'Push notifications',
    'tripUpdates': 'Trip updates',
    'paymentAlerts': 'Payment alerts',
    'promotions': 'Promotions & offers',
    'notificationsNote': 'These preferences are stored on this device.',
    'notificationsEmpty': 'No notifications yet',
    'notificationsOffline': "You're offline. Showing saved notifications.",
    'notificationsOfflineEmpty':
        "You're offline. Notifications will be delivered when you reconnect.",
    'notificationsQueued':
        'Saved on this device. It will sync when you reconnect.',
    'newNotification': 'New notification',
    'markAllRead': 'Mark all as read',
    'allRead': 'All caught up',

    // Language
    'english': 'English',
    'amharic': 'አማርኛ',
    'languageChanged': 'Language updated',

    // Security
    'biometricLock': 'Biometric app lock',
    'biometricLockSubtitle':
        'Require your fingerprint, face, or device PIN to open DiDa.',
    'biometricUnavailable':
        'Set up a screen lock or biometrics on this device first.',
    'biometricPrompt': 'Unlock DiDa',
    'biometricFailed': 'Authentication failed. Try again.',
    'lockedTitle': 'DiDa is locked',
    'lockedBody': 'Unlock to continue where you left off.',
    'unlock': 'Unlock',
    'securityNote':
        'Your biometric data never leaves this device. DiDa only receives a yes or no from your phone.',

    // Privacy
    'privacyBody':
        'DiDa collects the information you provide when you create an account: your name, email address, and optional phone number.\n\nWe use this information to operate your wallet, process fares, show your trip history, and keep your account secure. Payment and trip records are linked to your passenger account.\n\nWe do not sell your personal data. We share it only with service providers that help us run DiDa, or when the law requires it.\n\nYou can edit your profile at any time. Deleting your account permanently removes your profile, wallet, trips, tickets, complaints, and notifications, and deactivates any NFC cards linked to it.\n\nContact support@dida.et with any privacy questions.',

    // Help
    'helpBody':
        'Need a hand? Check the answers below or email our team. We usually reply within one working day.',
    'faq1Q': 'How do I pay my bus fare?',
    'faq1A':
        'Tap your DiDa NFC card on the driver reader, or open Pay with phone and hold your phone near the reader.',
    'faq2Q': 'How do I top up my wallet?',
    'faq2A':
        'Open Home and tap Top up. Choose an amount and confirm. Your new balance appears immediately.',
    'faq3Q': 'What happens if I lose my card?',
    'faq3A':
        'Open My cards and delete the lost card, then add a new one. Contact support if you need help.',
    'contactSupport': 'Contact support',
    'supportEmail': 'support@dida.et',

    // About
    'aboutBody':
        'DiDa is a cashless bus fare platform built for Addis Ababa. Tap, ride, and keep moving.',
    'versionLabel': 'Version',
    'terms': 'Terms of service',
    'termsBody':
        'By using DiDa you agree to keep your account information accurate, protect your password, and use the service only for lawful transit payments. Fares and wallet balances are non-transferable. DiDa may suspend accounts that are used fraudulently.',
    'madeIn': 'Made for Addis Ababa',
    // Live driver tracking
    'liveTracking': 'Live tracking',
    'driverLabel': 'Driver',
    'noDriversOnline': 'No drivers online right now',
    'follow': 'Follow',
    'stopFollow': 'Stop follow',
    'stale': 'Stale',
    'live': 'Live',
    'plate': 'Plate',
    'updatedAgo': 'Updated {time}',
    'updatedUnknown': 'Updated recently',
    'justNow': 'Just now',
    'recenterOnMe': 'Recenter on me',
    'openMapHint': 'Tap to open the live map',
    'tapDriverToFollow': 'Tap a driver to follow on the map',
    'driversShowHere': 'Online buses will appear here.',
    'distanceMeters': '{distance} m',
    'distanceKilometers': '{distance} km',
    'fromYou': 'from you',
    'enableLocationForDistance': 'Turn on location to see how far each bus is',
    'locationOffMap': 'Turn on location to see yourself on the map',
    'locationPermissionNeeded':
        'Allow location access to see yourself on the map',
    // Bus routes
    'busRoutes': 'Bus routes',
    'busRoutesSubtitle': 'Routes and fares',
    'busRoutesHint': 'View all routes and fares',
    'fare': 'Fare',
    'stops': 'Stops',
    'noRoutesAvailable': 'No routes available yet',
    'noRoutesMessage':
        'Routes added by the transport authority will appear here.',
  },
  'am': {
    // Shared
    'appTitle': 'ዲዳ ተሳፋሪ',
    'tagline': 'ይንኩ። ይጓዙ። ተጨርሷል።',
    'back': 'ተመለስ',
    'cancel': 'ሰርዝ',
    'delete': 'ሰርዝ',
    'save': 'ለውጦችን አስቀምጥ',
    'saving': 'በማስቀመጥ ላይ...',
    'done': 'ተጠናቋል',
    'tryAgain': 'እንደገና ይሞክሩ',
    'refresh': 'አድስ',
    'close': 'ዝጋ',
    'errorGeneric': 'የተሳሳተ ነገር ተከስቷል። እባክዎ እንደገና ይሞክሩ።',
    'networkError': 'ግንኙነትዎን ያረጋግጡ እና እንደገና ይሞክሩ።',
    'sessionExpired': 'የእርስዎ ክፍለ ጊዜ አልቋል። እባክዎ እንደገና ይግቡ።',
    'optional': 'አማራጭ',
    'etb': 'ብር',
    'recently': 'በቅርብ ጊዜ',
    'today': 'ዛሬ',
    'passenger': 'ተሳፋሪ',
    'passengerUpper': 'ተሳፋሪ',
    'appVersion': 'ዲዳ ተሳፋሪ · 1.0.0',

    // Auth
    'createAccountSubtitle': 'የተሳፋሪ መለያዎን ይፍጠሩ',
    'fullName': 'ሙሉ ስም',
    'email': 'ኢሜይል',
    'password': 'የይለፍ ቃል',
    'phoneOptional': 'ስልክ (አማራጭ)',
    'createAccount': 'መለያ ፍጠር',
    'signIn': 'ይግቡ',
    'alreadyHaveAccount': 'መለያ አለዎት? ይግቡ',
    'newToDida': 'ዲዳ አዲስ ነው? መለያ ይፍጠሩ',
    'fieldRequired': 'ይህ መስክ ያስፈልጋል',
    'invalidEmail': 'ትክክለኛ ኢሜይል ያስገቡ',
    'passwordTooShort': 'የይለፍ ቃል ቢያንስ 6 ፊደላት መሆን አለበት',
    'invalidCredentials': 'ኢሜይል ወይም የይለፍ ቃል ትክክል አይደለም',
    'emailRegistered': 'ይህ ኢሜይል አስቀድሞ ተመዝግቧል',
    'noPasswordUseReset':
        'ይህ መለያ የይለፍ ቃል የለውም። "የይለፍ ቃል ረሱ?" በመጠቀም ይፍጠሩ።',
    'wrongCurrentPassword': 'የአሁኑ የይለፍ ቃል ትክክል አይደለም',
    'forgotPassword': 'የይለፍ ቃል ረሱ?',
    'forgotPasswordSubtitle': 'የይለፍ ቃልዎን ለመቀየር ኮድ በኢሜይል እንልካለን',
    'newPasswordSubtitle': 'ለመለያዎ አዲስ የይለፍ ቃል ይምረጡ',
    'register': 'ይመዝገቡ',
    'verifyAndCreate': 'አረጋግጥና መለያ ፍጠር',
    'sendResetCode': 'የመቀየሪያ ኮድ ላክ',
    'verifyCode': 'ኮድ አረጋግጥ',
    'resetPassword': 'የይለፍ ቃል ቀይር',
    'verifyCodeSubtitle': 'በኢሜይል የተላከውን ባለ 6 አሃዝ ኮድ ያስገቡ',
    'verificationCode': 'የማረጋገጫ ኮድ',
    'invalidCode': 'በኢሜይል የተላከውን ባለ 6 አሃዝ ኮድ ያስገቡ',
    'otpSentTo':
        'ወደ {email} ባለ 6 አሃዝ ኮድ ልከናል። ካልደረሰዎት የስፓም ሳጥንዎን ይመልከቱ።',
    'resetCodeSentTo':
        '{email} ከተመዘገበ፣ ኮድ በመንገድ ላይ ነው። የስፓም ሳጥንዎን ይመልከቱ።',
    'codeResentTo': 'አዲስ ኮድ ወደ {email} ተልኳል።',
    'resendCode': 'ኮድ እንደገና ላክ',
    'resendCodeIn': 'በ{seconds} ሰከንድ እንደገና ላክ',
    'changeEmail': 'ሌላ ኢሜይል ተጠቀም',
    'backToSignIn': 'ወደ መግቢያ ተመለስ',
    'codeVerified': 'ኮድ ተረጋግጧል። አዲስ የይለፍ ቃል ይምረጡ።',
    'passwordResetDone': 'የይለፍ ቃል ተቀይሯል። በአዲሱ የይለፍ ቃል ይግቡ።',
    'codeExpired': 'ኮዱ ጊዜው አልፎበታል። አዲስ ኮድ ይጠይቁ።',
    'tooManyOtpAttempts': 'ብዙ የተሳሳቱ ሙከራዎች። አዲስ ኮድ ይጠይቁ።',
    'nfcSettingsFailed': 'የNFC ቅንብሮችን መክፈት አልተቻለም። ቅንብሮች > NFC ን ከፍተው ያብሩት።',

    // Navigation
    'home': 'መነሻ',
    'trips': 'ጉዞዎች',
    'cards': 'ካርዶች',
    'profile': 'መገለጫ',
    'pay': 'ይክፈሉ',

    // Home
    'notifications': 'ማሳወቂያዎች',
    'addYourCard': 'ካርድዎን ይጨምሩ',
    'spentToday': 'ዛሬ {amount} ብር ተወግዷል',
    'noSpendToday': 'ዛሬ ወጪ የለም',
    'topUp': 'ሂሳብ ሙላ',
    'addCard': 'ካርድ ጨምር',
    'payPhone': 'በስልክ ክፈል',
    'recentTrips': 'የቅርብ ጊዜ ጉዞዎች',
    'viewAll': 'ሁሉንም ይመልከቱ',
    'noTripsYet': 'እስካሁን ጉዞ የለም',
    'ridesShowHere': 'ጉዞዎችዎ እዚህ ይታያሉ።',
    'trip': 'ጉዞ',
    'notificationSettings': 'የማሳወቂያ ቅንብሮች',

    // Trips
    'rideActivity': 'የጉዞ እንቅስቃሴዎ',
    'monthly': 'ወርሃዊ',
    'weekly': 'ሳምንታዊ',
    'daily': 'ዕለታዊ',
    'totalSpent': 'ጠቅላላ ወጪ',
    'averageFare': 'አማካይ ተመን',
    'allTrips': 'ሁሉም ጉዞዎች',
    'noTripsInRange': 'በዚህ ጊዜ ጉዞ የለም',
    'switchRange': 'ክልሉን ይቀይሩ ወይም ጉዞ ያድርጉ።',

    // Cards
    'myCards': 'የእኔ ካርዶች',
    'tapCardToPay': 'ለመክፈል ካርድዎን በአሽከርካሪው አንባቢ ላይ ይንኩ',
    'noCardsYet': 'እስካሁን ካርድ የለም',
    'addNfcCard': 'ያለመተየብ ለጉዞዎ ለመክፈል NFC ካርድ ይጨምሩ።',

    // Profile
    'profileSubtitle': 'መለያ እና ምርጫዎች',
    'editProfile': 'መገለጫ አስተካክል',
    'editProfileSubtitle': 'ስምዎን፣ ኢሜይልዎን እና ስልክዎን ያሻሽሉ',
    'changePassword': 'የይለፍ ቃል ቀይር',
    'setPassword': 'የይለፍ ቃል አዘጋጅ',
    'changePasswordSubtitle': 'መለያዎን ደህንነቱ የተጠበቀ ያድርጉ',
    'deleteAccount': 'መለያ ሰርዝ',
    'deleteAccountSubtitle': 'ውሂብዎን ለዘላለም ያስወግዱ',
    'security': 'ደህንነት',
    'securitySubtitle': 'ባዮሜትሪክ መቆለፊያ እና የይለፍ ቃል',
    'privacyPolicy': 'የግላዊነት መመሪያ',
    'privacySubtitle': 'ዲዳ ውሂብዎን እንዴት እንደሚይዝ',
    'helpSupport': 'እገዛ እና ድጋፍ',
    'helpSubtitle': 'እኛ ለእርዳታ እዚህ ነን',
    'about': 'ስለ ዲዳ',
    'aboutSubtitle': 'የመተግበሪያ መረጃ እና ሕጋዊ',
    'language': 'ቋንቋ',
    'languageSubtitle': 'ለመላው መተግበሪያ ቋንቋ ይምረጡ',
    'account': 'መለያ',
    'preferences': 'ምርጫዎች',
    'more': 'ተጨማሪ',
    'logOut': 'ውጣ',
    'logOutConfirm': 'በእርግጥ መውጣት ይፈልጋሉ?',

    // Top up
    'topUpTitle': 'ሂሳብ ሙላ',
    'addMoneyToWallet': 'በኪስ ቦርሳዎ ገንዘብ ይጨምሩ',
    'amount': 'መጠን',
    'enterAmount': 'ትክክለኛ መጠን ያስገቡ',
    'topUpRange': 'ከ{min} እስከ {max} ብር ያስገቡ',
    'paymentCancelled': 'ክፍያው ተሰርዟል',
    'paymentFailed': 'ክፍያው አልተሳካም። እባክዎ እንደገና ይሞክሩ።',
    'paymentPending': 'ክፍያው አሁንም በመጠባበቅ ላይ ነው። Chapa ሲያረጋግጥ ቀሪ ሂሳብዎ ይዘምናል።',
    'topUpSuccess': 'ሂሳብ መሙላት ተሳክቷል',
    'secureCheckout': 'ደህንነቱ የተጠበቀ ክፍያ',
    'paymentPageError': 'የክፍያ ገጹን መጫን አልተቻለም። ግንኙነትዎን ያረጋግጡ እና እንደገና ይሞክሩ።',
    'paymentCancelTitle': 'ክፍያውን ይሰርዙ?',
    'paymentCancelBody':
        'አሁን ከወጡ Chapa ክፍያውን ሊያጠናቅቅ ይችላል። እንደገና ከመሞከርዎ በፊት ቀሪ ሂሳብዎን ያረጋግጡ።',
    'continuePayment': 'ክፍያውን ይቀጥሉ',
    'leavePayment': 'ውጣ',
    'backToTopUp': 'ወደ ሂሳብ መሙላት ተመለስ',

    // NFC card scan
    'nfcTurnedOff': 'NFC ጠፍቷል',
    'turnOnNfcToPay': 'በስልክዎ ለመክፈል NFC ያብሩ።',
    'notNow': 'አሁን አይደለም',
    'openSettings': 'ቅንብሮችን ክፈት',
    'phonePayNeedsNfc': 'የስልክ ክፍያ NFC ያለው Android ስልክ ይፈልጋል።',
    'cardAddedToCards': 'ካርዱ ወደ የእኔ ካርዶች ተጨምሯል',
    'turnOnNfcToScan': 'ካርድ ለመቃኘት NFC ያብሩ። የካርዱን የህትመት ቁጥር በእጅም ማስገባት ይችላሉ።',
    'enterManually': 'በእጅ ያስገቡ',
    'noCardDetected': 'ካርድ አልተገኘም። ካርዱን ከስልክዎ ጀርባ ያድርጉ እና እንደገና ይሞክሩ።',
    'nfcStartFailed': 'የNFC አንባቢ ማስጀመር አልተቻለም። NFC መብራቱን ያረጋግጡ እና እንደገና ይሞክሩ።',
    'tagReadFailed': 'ይህ መለያ ሊነበብ አልቻለም። ሌላ ካርድ ይሞክሩ።',
    'cardAddFailed': 'ይህን ካርድ ማከል አልተቻለም። ግንኙነትዎን ያረጋግጡ።',
    'enterCardId': 'በካርዱ ላይ የሚታተመውን የካርድ ቁጥር ያስገቡ።',
    'linkNfcCard': 'NFC የመጓጓዣ ካርድ ያገናኙ',
    'cardAdded': 'ካርድ ተጨምሯል',
    'nowInMyCards': 'አሁን በእኔ ካርዶች ውስጥ ነው።',
    'nfcUnsupportedManual':
        'NFC በዚህ ስልክ አይገኝም። በካርዱ ላይ የሚታተመውን የካርድ ቁጥር ያስገቡ።',
    'cardIdFallback': 'በካርዱ ላይ የሚታተመውን የካርድ ቁጥር ያስገቡ። ማንበብ ሲያልቅ ይህ አማራጭ ነው።',
    'cardDetails': 'የካርድ ዝርዝሮች',
    'cardId': 'የካርድ መታወቂያ',
    'printNumber': 'የህትመት ቁጥር',
    'printNumberHelp': 'አስተዳዳሪው ካርዱን ሲመዘግብ በካርዱ ላይ የሚታተመው ቁጥር ነው።',
    'nicknameOptional': 'ቅምጥል (አማራጭ)',
    'addingCard': 'ካርድ በመጨመር ላይ...',
    'scanCardInstead': 'በምትኩ ካርድ ቃኝ',
    'holdCardBack': 'ካርድዎን ከስልክዎ ጀርባ ያድርጉ',
    'readingCard': 'ካርድ በማንበብ ላይ...',
    'keepCardStill': 'እስኪነበብ ድረስ ካርዱን አይንቀሳቅሱ።',
    'nfcOffScanOrManual': 'NFC ጠፍቷል። ለመቃኘት ያብሩት፣ ወይም የካርድ ቁጥሩን በእጅ ያስገቡ።',
    'openNfcSettings': 'የNFC ቅንብሮችን ክፈት',
    'enterIdManually': 'የካርድ ቁጥር በእጅ ያስገቡ',

    // Phone pay
    'refreshPassFailed': 'ፓሱን ማደስ አልተቻለም። ለመሞከር ይንኩ።',
    'startPhonePayFailed': 'የስልክ ክፍያ መጀመር አልተቻለም። ግንኙነትዎን ያረጋግጡ።',
    'passExpired': 'ይህ ፓስ ጊዜው አልፏል። አዲስ ለመፍጠር ይንኩ።',
    'payWithPhone': 'በስልክ ይክፈሉ',
    'oneTapNfc': 'በአንድ ንክኪ NFC ተመን ክፍያ',
    'holdPhoneNearDriver': 'ስልክዎን በአሽከርካሪው ስልክ አጠገብ ያድርጉ',
    'keepScreenOpen': 'አሽከርካሪው ተመኑን እስኪያረጋግጥ ድረስ ይህን ገጽ ክፈት ያድርጉ።',
    'passActive': 'ፓስ ንቁ ነው',
    'retryRefresh': 'እንደገና አድስ',
    'passInfo':
        'ይህ ፓስ አንድ ጊዜ ብቻ ይሠራል። ይህ ገጽ ክፈት እያለ በራስ-ሰር ይታደሳል። አሽከርካሪው ማንበብ ካልቻለ ስልክዎን በአንባቢው ጀርባ ላይ ቀስ ብለው ያንቀሳቅሱ።',
    'passNotActive': 'ፓስ ንቁ አይደለም',
    'createNewPassToPay': 'ለመክፈል አዲስ ፓስ ይፍጠሩ።',
    'createNewPass': 'አዲስ ፓስ ፍጠር',

    // Onboarding
    'stepOf': 'ደረጃ {current} ከ{total}',
    'onboarding1Title': 'ይንኩ። ይጓዙ።\nተጨርሷል።',
    'onboarding1Body':
        'የአውቶቡስ ተመንዎን በስልክዎ ወይም በዲዳ ካርድ ይክፈሉ። ጥሬ ገንዘብ የለም። ሰልፍ የለም።',
    'onboarding2Title': 'በሰከንዶች\nሂሳብ ይሙሉ።',
    'onboarding2Body': 'በቅጽበት ገንዘብ ይጨምሩ እና ለሁሉም ጉዞ ቀሪ ሂሳብዎን ዝግጁ ያድርጉ።',
    'onboarding3Title': 'ሁሉም ጉዞ፣\nይከታተላል።',
    'onboarding3Body': 'ተመኖችዎን፣ መንገዶችዎን እና ወጪዎን በአንድ ቦታ ይመልከቱ።',
    'skip': 'ዝለል',
    'getStarted': 'ጀምር',
    'next': 'ቀጣይ',

    // Edit profile
    'personalInfo': 'የግል መረጃ',
    'editProfileHint': 'ኢሜይልዎ ወደ ዲዳ ለመግባት ያገለግላል።',
    'profileUpdated': 'መገለጫ ተሻሽሏል',
    'phoneHint': '+251 9XX XXX XXX',

    // Change password
    'currentPassword': 'የአሁኑ የይለፍ ቃል',
    'newPassword': 'አዲስ የይለፍ ቃል',
    'confirmNewPassword': 'አዲሱን የይለፍ ቃል ያረጋግጡ',
    'passwordChanged': 'የይለፍ ቃል ተቀይሯል',
    'passwordNotSet': 'ይህ መለያ እስካሁን የይለፍ ቃል የለውም። በኢሜይልም ለመግባት አንድ ይፍጠሩ።',
    'passwordsDoNotMatch': 'የይለፍ ቃላቱ አይመሳሰሉም',
    'currentPasswordRequired': 'የአሁኑን የይለፍ ቃል ያስገቡ',

    // Delete account
    'deleteAccountTitle': 'መለያ ይሰረዝ?',
    'deleteAccountBody':
        'ይህ መገለጫዎን፣ ኪስ ቦርሳዎን፣ ጉዞዎችዎን፣ ትኬቶችዎን፣ ቅሬታዎችዎን እና ማሳወቂያዎችዎን ለዘላለም ይሰርዛል። ከመለያዎ ጋር የተገናኙ NFC ካርዶች ይቦዘናሉ። ይህ መመለስ አይችልም።',
    'typeDelete': 'ለማረጋገጥ DELETE ይተይቡ',
    'deleteMismatch': 'ለማረጋገጥ DELETE በትክክል ይተይቡ',
    'deleting': 'በመሰረዝ ላይ...',
    'accountDeleted': 'መለያዎ ተሰርዟል።',

    // Notification settings
    'notificationsSubtitle': 'ስለ ምን ማሳወቂያ እንዲደርስዎ ይምረጡ',
    'pushNotifications': 'የግፋ ማሳወቂያዎች',
    'tripUpdates': 'የጉዞ ማሻሻያዎች',
    'paymentAlerts': 'የክፍያ ማሳወቂያዎች',
    'promotions': 'ማስተዋወቂያዎች እና ቅናሾች',
    'notificationsNote': 'እነዚህ ምርጫዎች በዚህ መሳሪያ ላይ ይቀመጣሉ።',
    'notificationsEmpty': 'እስካሁን ማሳወቂያ የለም',
    'notificationsOffline': 'ከመስመር ውጭ ነዎት። የተቀመጡ ማሳወቂያዎችን በማሳየት ላይ።',
    'notificationsOfflineEmpty':
        'ከመስመር ውጭ ነዎት። እንደገና ሲገናኙ ማሳወቂያዎች ይደርሳሉ።',
    'notificationsQueued':
        'በዚህ መሳሪያ ተቀምጧል። እንደገና ሲገናኙ ይመሳሰላል።',
    'newNotification': 'አዲስ ማሳወቂያ',
    'markAllRead': 'ሁሉንም እንደተነበበ ምልክት አድርግ',
    'allRead': 'ሁሉም ተነቧል',

    // Language
    'english': 'English',
    'amharic': 'አማርኛ',
    'languageChanged': 'ቋንቋ ተቀይሯል',

    // Security
    'biometricLock': 'ባዮሜትሪክ የመተግበሪያ መቆለፊያ',
    'biometricLockSubtitle': 'ዲዳን ለመክፈት የጣት አሻራ፣ ፊት ወይም የመሳሪያ ፒን ይፈልጋል።',
    'biometricUnavailable': 'መጀመሪያ በዚህ መሳሪያ ላይ የስክሪን መቆለፊያ ወይም ባዮሜትሪክ ያዘጋጁ።',
    'biometricPrompt': 'ዲዳን ይክፈቱ',
    'biometricFailed': 'ማረጋገጫ አልተሳካም። እንደገና ይሞክሩ።',
    'lockedTitle': 'ዲዳ ተቆልፏል',
    'lockedBody': 'ከቆሙበት ለመቀጠል ይክፈቱ።',
    'unlock': 'ክፈት',
    'securityNote':
        'የባዮሜትሪክ ውሂብዎ ከዚህ መሳሪያ አይወጣም። ዲዳ ከስልክዎ የሚቀበለው አዎ ወይም አይደለም ብቻ ነው።',

    // Privacy
    'privacyBody':
        'ዲዳ መለያ ሲፈጥሩ የሚሰጡትን መረጃ ይሰበስባል፡ ስምዎን፣ ኢሜይልዎን እና አማራጭ ስልክ ቁጥርዎን።\n\nይህን መረጃ የኪስ ቦርሳዎን ለማስተዳደር፣ ተመኖችን ለማስኬድ፣ የጉዞ ታሪክዎን ለማሳየት እና መለያዎን ደህንነቱ የተጠበቀ ለማድረግ እንጠቀማለን። የክፍያ እና የጉዞ መዝገቦች ከተሳፋሪ መለያዎ ጋር ይገናኛሉ።\n\nየግል ውሂብዎን አንሸጥም። ዲዳን ለማስኬድ ከሚረዱ አገልግሎት አቅራቢዎች ጋር ብቻ፣ ወይም ሕጉ ሲያስፈልግ እናጋራለን።\n\nመገለጫዎን በማንኛውም ጊዜ ማሻሻል ይችላሉ። መለያዎን መሰረዝ መገለጫዎን፣ ኪስ ቦርሳዎን፣ ጉዞዎችዎን፣ ትኬቶችዎን፣ ቅሬታዎችዎን እና ማሳወቂያዎችዎን ለዘላለም ያስወግዳል፣ እንዲሁም ከመለያዎ ጋር የተገናኙ NFC ካርዶችን ያቦዝናል።\n\nለግላዊነት ጥያቄዎች support@dida.et ያግኙ።',

    // Help
    'helpBody':
        'እርዳታ ይፈልጋሉ? ከታች ያሉትን መልሶች ይመልከቱ ወይም በኢሜይል ያግኙን። በአንድ የሥራ ቀን ውስጥ እንመልሳለን።',
    'faq1Q': 'የአውቶቡስ ተመኔን እንዴት እከፍላለሁ?',
    'faq1A':
        'የዲዳ NFC ካርድዎን በአሽከርካሪው አንባቢ ላይ ይንኩ፣ ወይም በስልክ ይክፈሉ ገጽ ከፍተው ስልክዎን በአንባቢው አጠገብ ያድርጉ።',
    'faq2Q': 'ኪስ ቦርሳዬን እንዴት እሞላለሁ?',
    'faq2A':
        'መነሻ ገጽ ከፍተው ሂሳብ ሙላ ይንኩ። መጠን ይምረጡ እና ያረጋግጡ። አዲሱ ቀሪ ሂሳብ ወዲያውኑ ይታያል።',
    'faq3Q': 'ካርዴን ካጣሁ ምን ይሆናል?',
    'faq3A':
        'የእኔ ካርዶች ገጽ ከፍተው የጠፋውን ካርድ ይሰርዙ፣ ከዚያ አዲስ ይጨምሩ። እርዳታ ከፈለጉ ድጋፍን ያግኙ።',
    'contactSupport': 'ድጋፍን ያግኙ',
    'supportEmail': 'support@dida.et',

    // About
    'aboutBody':
        'ዲዳ ለአዲስ አበባ የተሰራ ጥሬ ገንዘብ የሌለው የአውቶቡስ ተመን መድረክ ነው። ይንኩ፣ ይጓዙ፣ ይቀጥሉ።',
    'versionLabel': 'ስሪት',
    'terms': 'የአገልግሎት ውል',
    'termsBody':
        'ዲዳን በመጠቀም የመለያ መረጃዎን ትክክል ለማድረግ፣ የይለፍ ቃልዎን ለመጠበቅ እና አገልግሎቱን ለሕጋዊ የመጓጓዣ ክፍያ ብቻ ለመጠቀም ተስማምተዋል። ተመኖች እና የኪስ ቦርሳ ቀሪ ሂሳብ ሊተላለፍ አይችልም። ዲዳ በማጭበርበር የሚጠቀሙ መለያዎችን ሊያግድ ይችላል።',
    'madeIn': 'ለአዲስ አበባ የተሰራ',
    // Live driver tracking
    'liveTracking': 'የቀጥታ ክትትል',
    'driverLabel': 'አሽከርካሪ',
    'noDriversOnline': 'በአሁኑ ጊዜ ምንም አሽከርካሪ በመስመር ላይ የለም',
    'follow': 'ተከታተል',
    'stopFollow': 'መከታተል አቁም',
    'stale': 'የቆመ',
    'live': 'ቀጥታ',
    'plate': 'የሰሌዳ ቁጥር',
    'updatedAgo': 'የተዘመነው {time}',
    'updatedUnknown': 'በቅርቡ ተዘምኗል',
    'justNow': 'አሁን',
    'recenterOnMe': 'ወደ እኔ መመለስ',
    'openMapHint': 'የቀጥታ ካርታውን ለመክፈት ይንኩ',
    'tapDriverToFollow': 'በካርታው ላይ ለመከተል አሽከርካሪውን ይንኩ',
    'driversShowHere': 'በመስመር ላይ ያሉ አውቶቡሶች እዚህ ይታያሉ።',
    'distanceMeters': '{distance} ሜ',
    'distanceKilometers': '{distance} ኪሜ',
    'fromYou': 'ከእርስዎ',
    'enableLocationForDistance':
        'እያንዳንዱ አውቶቡስ ምን ያህል ርቀት ላይ እንደሆነ ለማየት ቦታን ያብሩ',
    'locationOffMap': 'ራስዎን በካርታው ላይ ለማየት ቦታን ያብሩ',
    'locationPermissionNeeded': 'ራስዎን በካርታው ላይ ለማየት የቦታ ፈቃድ ይስጡ',
    // Bus routes
    'busRoutes': 'የአውቶቡስ መስመሮች',
    'busRoutesSubtitle': 'መስመሮች እና ተርፎች',
    'busRoutesHint': 'ሁሉንም መስመሮች እና ተርፎች ይመልከቱ',
    'fare': 'ተርፍ',
    'stops': 'ማቆሚያዎች',
    'noRoutesAvailable': 'እስካሁን ምንም መስመር የለም',
    'noRoutesMessage':
        'በትራንስፖርት ባለስልጣን የተጨመሩ መስመሮች እዚህ ይታያሉ።',
  },
};
