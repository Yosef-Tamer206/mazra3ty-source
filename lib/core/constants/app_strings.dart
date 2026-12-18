import 'package:easy_localization/easy_localization.dart';

abstract class AppStrings {
  static String get appTitle => 'appTitle'.tr();
  // مزرعتي
  static String get farmSubtitle => 'farmSubtitle'.tr();
  // إدارة حسابات الدواجن والتجار
  static String get homeTitle => 'homeTitle'.tr();
  // حسابات المزرعة والتجار
  static String get defaultFarmName => 'defaultFarmName'.tr();
  // مزرعة الخير
  static String get defaultOwnerName => 'defaultOwnerName'.tr();
  // أحمد وليد
  static String get farmSetupTitle => 'farmSetupTitle'.tr();
  // إعداد المزرعة
  static String get farmSetupSubtitle => 'farmSetupSubtitle'.tr();
  // مرحباً بك! يرجى إدخال بيانات المزرعة للبدء
  static String get farmNameLabel => 'farmNameLabel'.tr();
  // اسم المزرعة
  static String get ownerNameLabel => 'ownerNameLabel'.tr();
  // اسم المالك
  static String get editFarmProfile => 'editFarmProfile'.tr();
  // تعديل بيانات المزرعة
  static String get startApp => 'startApp'.tr();
  // حفظ وابدأ الاستخدام
  static String get navHistory => 'navHistory'.tr();
  // السجل
  static String get navHome => 'navHome'.tr();
  // الرئيسية
  static String get navTraders => 'navTraders'.tr();
  // التجار
  static String get navAccounts => 'navAccounts'.tr();
  // الحسابات
  static String get navRecords => 'navRecords'.tr();
  // السجلات
  static String get navStatistics => 'navStatistics'.tr();
  // الإحصائيات
  static String get addTrader => 'addTrader'.tr();
  // إضافة تاجر
  static String get addTraderTitle => 'addTraderTitle'.tr();
  // إضافة تاجر جديد
  static String get traderNameLabel => 'traderNameLabel'.tr();
  // اسم التاجر
  static String get vehicleNumberLabel => 'vehicleNumberLabel'.tr();
  // رقم السيارة / النمرة
  static String get traderDetails => 'traderDetails'.tr();
  // تفاصيل التاجر
  static String get enterAccounts => 'enterAccounts'.tr();
  // إضافة عربه اخرى
  static String get traderAccountsTitle => 'traderAccountsTitle'.tr();
  // حسابات التاجر
  static String get selectTrader => 'selectTrader'.tr();
  // اختر التاجر
  static String get selectTraderPrompt => 'selectTraderPrompt'.tr();
  // يرجى اختيار تاجر أولاً لتسجيل الحسابات
  static String get cageCountLabel => 'cageCountLabel'.tr();
  // عدد الأقفاص
  static String get weightLabel => 'weightLabel'.tr();
  // الوزن (كجم)
  static String get totalCages => 'totalCages'.tr();
  // إجمالي عدد الأقفاص
  static String get totalWeight => 'totalWeight'.tr();
  // إجمالي الوزن
  static String get calculateResult => 'calculateResult'.tr();
  // احسب الناتج
  static String get calculationResultTitle => 'calculationResultTitle'.tr();
  // نتيجة الحسابات
  static String get cageWeightLabel => 'cageWeightLabel'.tr();
  // وزن القفص
  static String get netCageWeightLabel => 'netCageWeightLabel'.tr();
  // صافي وزن الأقفاص
  static String get netWeightLabel => 'netWeightLabel'.tr();
  // الصافي
  static String get pricePerKgLabel => 'pricePerKgLabel'.tr();
  // سعر الكيلو
  static String get totalAmountLabel => 'totalAmountLabel'.tr();
  // المبلغ
  static String get goToPayment => 'goToPayment'.tr();
  // الذهاب إلى الدفع
  static String get paymentTitle => 'paymentTitle'.tr();
  // الدفع والتسليم
  static String get receivedAmountLabel => 'receivedAmountLabel'.tr();
  // المبلغ الواصل
  static String get remainingLabel => 'remainingLabel'.tr();
  // المتبقي
  static String get dueToTraderLabel => 'dueToTraderLabel'.tr();
  // له
  static String get tradersCount => 'tradersCount'.tr();
  // عدد التجار
  static String get totalCalculatedAmount => 'totalCalculatedAmount'.tr();
  // إجمالي المبالغ
  static String get totalReceivedAmount => 'totalReceivedAmount'.tr();
  // إجمالي الواصل
  static String get totalRemainingAmount => 'totalRemainingAmount'.tr();
  // إجمالي المتبقي
  static String get totalDueAmount => 'totalDueAmount'.tr();
  // إجمالي له
  static String get shareHistoryRecord => 'shareHistoryRecord'.tr();
  // مشاركة السجل
  static String get sharingError => 'sharingError'.tr();
  // حدث خطأ أثناء مشاركة السجل
  static String get deleteConfirmationTitle => 'deleteConfirmationTitle'.tr();
  // تأكيد الحذف
  static String get deleteConfirmationMessage => 'deleteConfirmationMessage'.tr();
  // سيؤدي حذف هذا التاجر إلى حذف جميع حساباته وسجلاته المرتبطة نهائياً. هل أنت تأكد من رغبتك في الحذف؟
  static String get add => 'add'.tr();
  // إضافة
  static String get edit => 'edit'.tr();
  // تعديل
  static String get delete => 'delete'.tr();
  // حذف
  static String get save => 'save'.tr();
  // حفظ
  static String get cancel => 'cancel'.tr();
  // إلغاء
  static String get confirm => 'confirm'.tr();
  // تأكيد
  static String get search => 'search'.tr();
  // بحث
  static String get back => 'back'.tr();
  // رجوع
  static String get currencyEGP => 'currencyEGP'.tr();
  // ج.م
  static String get date => 'date'.tr();
  // التاريخ
  static String get historyDetails => 'historyDetails'.tr();
  // تفاصيل السجل
  static String get requiredField => 'requiredField'.tr();
  // هذا الحقل مطلوب
  static String get invalidNumber => 'invalidNumber'.tr();
  // يرجى إدخال رقم صحيح
  static String get noDataAvailable => 'noDataAvailable'.tr();
  // لا توجد بيانات حالياً
  static String get noTradersAvailable => 'noTradersAvailable'.tr();
  // لا يوجد تجار حالياً، يرجى إضافة تاجر جديد
  static String get operationSuccess => 'operationSuccess'.tr();
  // تمت العملية بنجاح
  static String get errorOccurred => 'errorOccurred'.tr();
  // حدث خطأ غير متوقع
  static String get editAccounts => 'editAccounts'.tr();
  // تعديل الحسابات
  static String get editedBadge => 'editedBadge'.tr();
  // معدل
  static String get settledBadge => 'settledBadge'.tr();
  // خالص
  static String get switchFarm => 'switchFarm'.tr();
  // تبديل المزرعة
  static String get createOrSwitchFarm => 'createOrSwitchFarm'.tr();
  // إنشاء / اختيار مزرعة
  static String get farmLabel => 'farmLabel'.tr();
  // المزرعة
  static String get deleteRecord => 'deleteRecord'.tr();
  // حذف السجل
  static String get deleteRecordSuccess => 'deleteRecordSuccess'.tr();
  // تم حذف السجل بنجاح
  static String get deleteRecordConfirmation => 'deleteRecordConfirmation'.tr();
  // سيؤدي حذف هذا السجل إلى حذف التاجر وجميع حساباته وسجلاته المرتبطة نهائياً. هل أنت تأكد من رغبتك في الحذف؟
  static String get editReceivedAmount => 'editReceivedAmount'.tr();
  // تعديل المبلغ الواصل
  static String get deleteFarm => 'deleteFarm'.tr();
  // حذف المزرعة
  static String get deleteFarmSuccess => 'deleteFarmSuccess'.tr();
  // تم حذف المزرعة وجميع بياناتها بنجاح
  static String get deleteFarmConfirmationTitle => 'deleteFarmConfirmationTitle'.tr();
  // تأكيد حذف المزرعة
  static String get deleteFarmConfirmationMessage => 'deleteFarmConfirmationMessage'.tr();
  // سيؤدي حذف هذه المزرعة إلى حذف المزرعة وجميع التجار والحسابات والسجلات المرتبطة بها نهائياً. هل أنت تأكد من رغبتك في الحذف؟
  static String get onboardingTitle1 => 'onboardingTitle1'.tr();
  // إدارة مزرعتك بسهولة
  static String get onboardingDesc1 => 'onboardingDesc1'.tr();
  // تابع التجار والحسابات وبيانات المزرعة من مكان واحد.
  static String get onboardingTitle2 => 'onboardingTitle2'.tr();
  // حسابات دقيقة وواضحة
  static String get onboardingDesc2 => 'onboardingDesc2'.tr();
  // سجّل الأوزان والمبالغ والتحصيلات والخوارج بكل سهولة.
  static String get onboardingTitle3 => 'onboardingTitle3'.tr();
  // كل تفاصيلك محفوظة
  static String get onboardingDesc3 => 'onboardingDesc3'.tr();
  // راجع السجل وشارك ملخص حساباتك في أي وقت.
  static String get skip => 'skip'.tr();
  // تخطي
  static String get navProfile => 'navProfile'.tr();
  // الملف الشخصي
  static String get profileTitle => 'profileTitle'.tr();
  // الملف الشخصي
  static String get profileSubtitle => 'profileSubtitle'.tr();
  // بيانات المزرعة والتطبيق
  static String get farmInfoSection => 'farmInfoSection'.tr();
  // معلومات المزرعة
  static String get appSettingsSection => 'appSettingsSection'.tr();
  // إعدادات التطبيق
  static String get farmOwnerRole => 'farmOwnerRole'.tr();
  // مالك المزرعة
  static String get themeSetting => 'themeSetting'.tr();
  // المظهر
  static String get languageSetting => 'languageSetting'.tr();
  // اللغة
  static String get aboutApp => 'aboutApp'.tr();
  // عن التطبيق
  static String get comingSoon => 'comingSoon'.tr();
  // قريباً
  static String get themeLight => 'themeLight'.tr();
  // Light
  static String get themeDark => 'themeDark'.tr();
  // Dark
  static String get themeSystem => 'themeSystem'.tr();
  // System
  static String get arabicLanguage => 'arabicLanguage'.tr();
  // العربية
  static String get editFarmTitle => 'editFarmTitle'.tr();
  // تعديل بيانات المزرعة
  static String get startNow => 'startNow'.tr();
  // ابدأ الآن
  static String get next => 'next'.tr();
  // التالي
  static String get darkModeSetting => 'darkModeSetting'.tr();
  // الوضع الداكن
  static String get createFarm => 'createFarm'.tr();
  // إنشاء مزرعة
  static String get shareHistoryPdf => 'shareHistoryPdf'.tr();
  // مشاركة السجل كـ PDF
  static String get generatingPdf => 'generatingPdf'.tr();
  // جاري تجهيز ملف الـ PDF...
  static String get pdfGeneratedSuccess => 'pdfGeneratedSuccess'.tr();
  // تم إنشاء ملف الـ PDF بنجاح
  static String get pdfGenerationError => 'pdfGenerationError'.tr();

  static String get pdfNothingToExport => 'pdfNothingToExport'.tr();

  static String get farmNotReady => 'farmNotReady'.tr();

  static String get emailNotConfirmed => 'emailNotConfirmed'.tr();

  static String get farmPhotoOwnerOnly => 'farmPhotoOwnerOnly'.tr();
  // حدث خطأ أثناء إنشاء ملف الـ PDF
  static String get editDailySummary => 'editDailySummary'.tr();
  // تعديل ملخص اليوم
  static String get saveChanges => 'saveChanges'.tr();
  // حفظ التعديلات
  static String get cashAmount => 'cashAmount'.tr();
  // نقدي
  static String get walletAmount => 'walletAmount'.tr();
  // محفظة إلكترونية
  static String get instapayAmount => 'instapayAmount'.tr();
  // إنستا باي
  static String get paymentBreakdown => 'paymentBreakdown'.tr();
  // تفاصيل الدفع
  static String get editPaymentBreakdown => 'editPaymentBreakdown'.tr();
  // تعديل تفاصيل الدفع
  static String get profileImageSuccess => 'profileImageSuccess'.tr();
  // تم تحديث صورة المزرعة بنجاح
  static String get profileImageError => 'profileImageError'.tr();
  // حدث خطأ أثناء تحديث الصورة
  static String get login => 'login'.tr();
  static String get signUp => 'signUp'.tr();
  static String get emailLabel => 'emailLabel'.tr();
  static String get passwordLabel => 'passwordLabel'.tr();
  static String get nameLabel => 'nameLabel'.tr();
  static String get newUserCreateAccount => 'newUserCreateAccount'.tr();
  static String get haveAccountSignIn => 'haveAccountSignIn'.tr();
  static String get invalidEmail => 'invalidEmail'.tr();
  static String get passwordTooShort => 'passwordTooShort'.tr();
  static String get myAccountId => 'myAccountId'.tr();
  static String get accountants => 'accountants'.tr();
  static String get addAccountant => 'addAccountant'.tr();
  static String get addAccountantById => 'addAccountantById'.tr();
  static String get accountantIdHint => 'accountantIdHint'.tr();
  static String get userNotFound => 'userNotFound'.tr();
  static String get cannotAddYourself => 'cannotAddYourself'.tr();
  static String get alreadyMember => 'alreadyMember'.tr();
  static String get addedToFarm => 'addedToFarm'.tr();
  static String get removeAccountant => 'removeAccountant'.tr();
  static String get removeAccountantConfirm => 'removeAccountantConfirm'.tr();
  static String get onlyOwnerCanManage => 'onlyOwnerCanManage'.tr();
  static String get notInFarmTitle => 'notInFarmTitle'.tr();
  static String get notInFarmBody => 'notInFarmBody'.tr();
  static String get viewOnlyFarm => 'viewOnlyFarm'.tr();
  static String get resumeCart => 'resumeCart'.tr();
  static String get draftFound => 'draftFound'.tr();
  static String get traderRecords => 'traderRecords'.tr();
  static String get financialRecords => 'financialRecords'.tr();
  static String get refresh => 'refresh'.tr();
  static String get addedBy => 'addedBy'.tr();
  static String get shareMyOperations => 'shareMyOperations'.tr();
  static String get signOut => 'signOut'.tr();
  static String get languageEnglish => 'languageEnglish'.tr();
  static String get onlyOwnerEdits => 'onlyOwnerEdits'.tr();
  static String get adminFarmsSection => 'adminFarmsSection'.tr();
  static String get adminPermissionsSection => 'adminPermissionsSection'.tr();
  static String get adminDangerSection => 'adminDangerSection'.tr();
  static String get cycleConfirmTitle => 'cycleConfirmTitle'.tr();
  static String get cycleConfirmMsg => 'cycleConfirmMsg'.tr();
  static String get cycleStart => 'cycleStart'.tr();
  static String get cycleStarted => 'cycleStarted'.tr();
  static String get cycleHistory => 'cycleHistory'.tr();
  static String get cycleNumber => 'cycleNumber'.tr();
  static String get cycleEmpty => 'cycleEmpty'.tr();
  static String get cycleReadOnly => 'cycleReadOnly'.tr();
  static String get cycleSales => 'cycleSales'.tr();
  static String get cycleCollected => 'cycleCollected'.tr();
  static String get cycleOutgoings => 'cycleOutgoings'.tr();
  static String get cycleTraders => 'cycleTraders'.tr();
  static String get cycleTransactions => 'cycleTransactions'.tr();
  static String get cycleCollections => 'cycleCollections'.tr();
  static String get cycleExpensesList => 'cycleExpensesList'.tr();
  static String get cycleNotes => 'cycleNotes'.tr();
  static String get cycleRecords => 'cycleRecords'.tr();
  static String get cycleNoData => 'cycleNoData'.tr();
  static String get opAddTrader => 'opAddTrader'.tr();
  static String get opEnterAccounts => 'opEnterAccounts'.tr();
  static String get opUpdateTrader => 'opUpdateTrader'.tr();
  static String get opDeleteTrader => 'opDeleteTrader'.tr();
  static String get opDailySettlement => 'opDailySettlement'.tr();
  static String get opCollection => 'opCollection'.tr();
  static String get opOutgoing => 'opOutgoing'.tr();
  static String get adminMakeFarmAdmin => 'adminMakeFarmAdmin'.tr();
  static String get adminMakeFarmAdminTitle => 'adminMakeFarmAdminTitle'.tr();
  static String get adminMakeFarmAdminMsg => 'adminMakeFarmAdminMsg'.tr();
  static String get adminMakeFarmAdminDone => 'adminMakeFarmAdminDone'.tr();
  static String get farmAdminBadge => 'farmAdminBadge'.tr();
  static String get ownerBadge => 'ownerBadge'.tr();
  static String get accountantBadge => 'accountantBadge'.tr();
  static String get viewerBadge => 'viewerBadge'.tr();
  static String get accountStatus => 'accountStatus'.tr();
  static String get accountSummary => 'accountSummary'.tr();
  static String get accountSummaryReport => 'accountSummaryReport'.tr();
  static String get addCollection => 'addCollection'.tr();
  static String get addOutgoing => 'addOutgoing'.tr();
  static String get cagesWeightExceeds => 'cagesWeightExceeds'.tr();
  static String get cagesWeightsDetails => 'cagesWeightsDetails'.tr();
  static String get collectionAdded => 'collectionAdded'.tr();
  static String get collectionDeleted => 'collectionDeleted'.tr();
  static String get collectionUpdated => 'collectionUpdated'.tr();
  static String get collectionsOutgoingsSummary => 'collectionsOutgoingsSummary'.tr();
  static String get collectionsTitle => 'collectionsTitle'.tr();
  static String get confirmSaveDaily => 'confirmSaveDaily'.tr();
  static String get couldNotCreateAccount => 'couldNotCreateAccount'.tr();
  static String get createAccount => 'createAccount'.tr();
  static String get dailySaveConfirmMessage => 'dailySaveConfirmMessage'.tr();
  static String get dailySummarySaved => 'dailySummarySaved'.tr();
  static String get deleteCollectionTitle => 'deleteCollectionTitle'.tr();
  static String get deleteOutgoingTitle => 'deleteOutgoingTitle'.tr();
  static String get devMobileBio => 'devMobileBio'.tr();
  static String get devWebBio => 'devWebBio'.tr();
  static String get draftRestored => 'draftRestored'.tr();
  static String get editCollection => 'editCollection'.tr();
  static String get editOutgoing => 'editOutgoing'.tr();
  static String get emailAlreadyRegistered => 'emailAlreadyRegistered'.tr();
  static String get enterAmountHint => 'enterAmountHint'.tr();
  static String get enterOnePaymentMethod => 'enterOnePaymentMethod'.tr();
  static String get enterOutgoingTitleHint => 'enterOutgoingTitleHint'.tr();
  static String get enterOutgoingsNotesHint => 'enterOutgoingsNotesHint'.tr();
  static String get enterRemainingHint => 'enterRemainingHint'.tr();
  static String get enterTraderNameHint => 'enterTraderNameHint'.tr();
  static String get enterValidEmail => 'enterValidEmail'.tr();
  static String get enterVehicleForTx => 'enterVehicleForTx'.tr();
  static String get finalNetAccount => 'finalNetAccount'.tr();
  static String get generalOutgoings => 'generalOutgoings'.tr();
  static String get generalOutgoingsTitle => 'generalOutgoingsTitle'.tr();
  static String get goToOutgoings => 'goToOutgoings'.tr();
  static String get haveAccountLogin => 'haveAccountLogin'.tr();
  static String get imageConvertFailed => 'imageConvertFailed'.tr();
  static String get invalidCredentials => 'invalidCredentials'.tr();
  static String get itemLabel => 'itemLabel'.tr();
  static String get itemNameLabel => 'itemNameLabel'.tr();
  static String get itemRequired => 'itemRequired'.tr();
  static String get net => 'net'.tr();
  static String get netReceivedMinusOutgoings => 'netReceivedMinusOutgoings'.tr();
  static String get noActiveFarm => 'noActiveFarm'.tr();
  static String get noCollections => 'noCollections'.tr();
  static String get noOutgoings => 'noOutgoings'.tr();
  static String get notesLabel => 'notesLabel'.tr();
  static String get outgoingAdded => 'outgoingAdded'.tr();
  static String get outgoingDeleted => 'outgoingDeleted'.tr();
  static String get outgoingUpdated => 'outgoingUpdated'.tr();
  static String get outgoingsTitle => 'outgoingsTitle'.tr();
  static String get passwordMin6 => 'passwordMin6'.tr();
  static String get passwordWeak => 'passwordWeak'.tr();
  static String get receivedBeforeLoading => 'receivedBeforeLoading'.tr();
  static String get recordedOperationDetails => 'recordedOperationDetails'.tr();
  static String get recordedTransactions => 'recordedTransactions'.tr();
  static String get remaining => 'remaining'.tr();
  static String get remainingMethod => 'remainingMethod'.tr();
  static String get retry => 'retry'.tr();
  static String get saveAndClear => 'saveAndClear'.tr();
  static String get share => 'share'.tr();
  static String get shareImageError => 'shareImageError'.tr();
  static String get summaryImageShared => 'summaryImageShared'.tr();
  static String get total => 'total'.tr();
  static String get totalNetWeight => 'totalNetWeight'.tr();

  static String get totalOutgoings => 'totalOutgoings'.tr();
  static String get totalReceived => 'totalReceived'.tr();
  static String get traderCollections => 'traderCollections'.tr();
  static String get traderCollectionsDetails => 'traderCollectionsDetails'.tr();
  static String get traderNameRequired => 'traderNameRequired'.tr();
  static String get unexpectedError => 'unexpectedError'.tr();
  static String get welcomeToMazra3ty => 'welcomeToMazra3ty'.tr();
  static String get remainingForTrader => 'remainingForTrader'.tr();
  static String get outgoingItemNum => 'outgoingItemNum'.tr();
  static String get traderNum => 'traderNum'.tr();
  static String get deleteOutgoingConfirm => 'deleteOutgoingConfirm'.tr();
  static String get deleteCollectionConfirm => 'deleteCollectionConfirm'.tr();
  static String get farmAccountSummary => 'farmAccountSummary'.tr();
  static String get rowCagesCount => 'rowCagesCount'.tr();
  static String get ownerLineDate => 'ownerLineDate'.tr();
  static String get ownerLine => 'ownerLine'.tr();

  static String get notAFarmMember => 'notAFarmMember'.tr();
  static String get permissionDeniedInFarm => 'permissionDeniedInFarm'.tr();
  static String get invalidDataError => 'invalidDataError'.tr();

  static String get errorGeneric => 'errorGeneric'.tr();
  static String get errorNetwork => 'errorNetwork'.tr();
  static String get errorTimeout => 'errorTimeout'.tr();
  static String get errorDuplicate => 'errorDuplicate'.tr();
  static String get errorRelatedData => 'errorRelatedData'.tr();
  static String get errorNotFound => 'errorNotFound'.tr();
  static String get errorSessionExpired => 'errorSessionExpired'.tr();
  static String get errorNotAuthorized => 'errorNotAuthorized'.tr();
  static String get errorAuthInvalid => 'errorAuthInvalid'.tr();
  static String get errorAuthEmailTaken => 'errorAuthEmailTaken'.tr();
  static String get errorAuthWeakPassword => 'errorAuthWeakPassword'.tr();
  static String get errorAuthNotConfirmed => 'errorAuthNotConfirmed'.tr();
  static String get errorAuthGeneric => 'errorAuthGeneric'.tr();
  static String get errorTooManyTries => 'errorTooManyTries'.tr();
  static String get errorCannotDeleteSelf => 'errorCannotDeleteSelf'.tr();
  static String get errorCannotDeleteAdmin => 'errorCannotDeleteAdmin'.tr();
  static String get errorAccountHasFarms => 'errorAccountHasFarms'.tr();

  static String get adminDetails => 'adminDetails'.tr();
  static String get adminEmail => 'adminEmail'.tr();
  static String get adminJoined => 'adminJoined'.tr();
  static String get adminLastSignIn => 'adminLastSignIn'.tr();
  static String get adminNever => 'adminNever'.tr();
  static String get adminFarmsCount => 'adminFarmsCount'.tr();
  static String get adminDeleteAccount => 'adminDeleteAccount'.tr();
  static String get adminDeleteConfirmTitle => 'adminDeleteConfirmTitle'.tr();
  static String get adminDeleteConfirmMsg => 'adminDeleteConfirmMsg'.tr();
  static String get adminDeletedMsg => 'adminDeletedMsg'.tr();
  static String get adminYou => 'adminYou'.tr();
  static String get adminIsAdmin => 'adminIsAdmin'.tr();
  static String get adminDelete => 'adminDelete'.tr();
  static String get adminCancel => 'adminCancel'.tr();
  static String get adminSignOut => 'adminSignOut'.tr();
  static String get adminSearchHint => 'adminSearchHint'.tr();
  static String get adminTransferFarm => 'adminTransferFarm'.tr();
  static String get adminTransferFarmTitle => 'adminTransferFarmTitle'.tr();
  static String get adminTransferFarmMsg => 'adminTransferFarmMsg'.tr();
  static String get adminTransferredFarmMsg => 'adminTransferredFarmMsg'.tr();
  static String get adminPickAccount => 'adminPickAccount'.tr();
  static String get errorAlreadyOwner => 'errorAlreadyOwner'.tr();
  static String get adminFarmAccess => 'adminFarmAccess'.tr();
  static String get adminAddFarm => 'adminAddFarm'.tr();
  static String get adminPickFarm => 'adminPickFarm'.tr();
  static String get adminPickRole => 'adminPickRole'.tr();
  static String get roleOwner => 'roleOwner'.tr();
  static String get roleAccountant => 'roleAccountant'.tr();
  static String get adminGrantAdmin => 'adminGrantAdmin'.tr();
  static String get adminTransferAdmin => 'adminTransferAdmin'.tr();
  static String get adminRevokeAdmin => 'adminRevokeAdmin'.tr();
  static String get adminGrantConfirmTitle => 'adminGrantConfirmTitle'.tr();
  static String get adminGrantConfirmMsg => 'adminGrantConfirmMsg'.tr();
  static String get adminTransferConfirmTitle => 'adminTransferConfirmTitle'.tr();
  static String get adminTransferConfirmMsg => 'adminTransferConfirmMsg'.tr();
  static String get adminRevokeConfirmTitle => 'adminRevokeConfirmTitle'.tr();
  static String get adminRevokeConfirmMsg => 'adminRevokeConfirmMsg'.tr();
  static String get adminGrantedMsg => 'adminGrantedMsg'.tr();
  static String get adminRevokedMsg => 'adminRevokedMsg'.tr();
  static String get adminTransferredMsg => 'adminTransferredMsg'.tr();
  static String get adminFarmAccessSaved => 'adminFarmAccessSaved'.tr();
  static String get adminSave => 'adminSave'.tr();
  static String get adminNoFarms => 'adminNoFarms'.tr();
  static String get errorCannotRevokeSelf => 'errorCannotRevokeSelf'.tr();
  static String get errorCannotTransferSelf => 'errorCannotTransferSelf'.tr();
  static String get errorLastAdmin => 'errorLastAdmin'.tr();
  static String get errorAccountIsFarmOwner => 'errorAccountIsFarmOwner'.tr();
  static String get errorInvalidRole => 'errorInvalidRole'.tr();
  static String get errorFarmNotFound => 'errorFarmNotFound'.tr();
  static String get adminFarmRemoved => 'adminFarmRemoved'.tr();

  static String get adminPanel => 'adminPanel'.tr();

  static String get sharedByLabel => 'sharedByLabel'.tr();

  static String get accountPending => 'accountPending'.tr();

  static String get adminApprove => 'adminApprove'.tr();

  static String get adminPending => 'adminPending'.tr();

  static String get adminApproved => 'adminApproved'.tr();

  static String get adminStatusApprovedMsg => 'adminStatusApprovedMsg'.tr();

  static String get adminStatusPendingMsg => 'adminStatusPendingMsg'.tr();

  static String get adminPanelSubtitle => 'adminPanelSubtitle'.tr();

  static String get adminAccounts => 'adminAccounts'.tr();

  static String get adminNoAccounts => 'adminNoAccounts'.tr();

  static String get adminBlock => 'adminBlock'.tr();

  static String get adminUnblock => 'adminUnblock'.tr();

  static String get adminBlocked => 'adminBlocked'.tr();

  static String get adminRemoveFromFarm => 'adminRemoveFromFarm'.tr();

  static String get adminNoFarm => 'adminNoFarm'.tr();

  static String get accountBlocked => 'accountBlocked'.tr();


  static String get adminAccountBlockedMsg => 'adminAccountBlockedMsg'.tr();

  static String get adminAccountUnblockedMsg => 'adminAccountUnblockedMsg'.tr();
  static String get vehicleNumberLine => 'vehicleNumberLine'.tr();

  static String get adminDashboard => 'adminDashboard'.tr();
  static String get adminStatAccounts => 'adminStatAccounts'.tr();
  static String get adminStatFarms => 'adminStatFarms'.tr();
  static String get adminStatTraders => 'adminStatTraders'.tr();
  static String get adminStatCollected => 'adminStatCollected'.tr();
  static String get adminStatOutgoings => 'adminStatOutgoings'.tr();
  static String get adminStatBalance => 'adminStatBalance'.tr();
  static String get adminAccountants => 'adminAccountants'.tr();
  static String get adminRecentSignups => 'adminRecentSignups'.tr();
  static String get adminNoRecentSignups => 'adminNoRecentSignups'.tr();
  static String get adminActivityTitle => 'adminActivityTitle'.tr();
  static String get adminActivityEntries => 'adminActivityEntries'.tr();
  static String get adminActivityAmount => 'adminActivityAmount'.tr();
  static String get adminActivityLast => 'adminActivityLast'.tr();
  static String get adminNoActivity => 'adminNoActivity'.tr();
  static String get adminPeriod7 => 'adminPeriod7'.tr();
  static String get adminPeriod30 => 'adminPeriod30'.tr();
  static String get adminPeriod90 => 'adminPeriod90'.tr();
  static String get adminPeriodAll => 'adminPeriodAll'.tr();
  static String get adminActivityHint => 'adminActivityHint'.tr();

  static String get adminTradersShort => 'adminTradersShort'.tr();
  static String get kgUnit => 'kgUnit'.tr();

  static String get adminStatCollectedPeriod => 'adminStatCollectedPeriod'.tr();
  static String get adminStatReceived => 'adminStatReceived'.tr();
  static String get adminCollectedShort => 'adminCollectedShort'.tr();

  static String get adminTabDashboard => 'adminTabDashboard'.tr();
  static String get adminTabAccounts => 'adminTabAccounts'.tr();
  static String get adminTabFarms => 'adminTabFarms'.tr();
  static String get adminTabAdmins => 'adminTabAdmins'.tr();
  static String get adminFarmMembers => 'adminFarmMembers'.tr();
  static String get adminAdminsHint => 'adminAdminsHint'.tr();
  static String get adminYouAreAdmin => 'adminYouAreAdmin'.tr();

  static String get forgotPassword => 'forgotPassword'.tr();
  static String get forgotPasswordTitle => 'forgotPasswordTitle'.tr();
  static String get forgotPasswordHint => 'forgotPasswordHint'.tr();
  static String get resetCodeLabel => 'resetCodeLabel'.tr();
  static String get resetCodeSentHint => 'resetCodeSentHint'.tr();
  static String get newPasswordLabel => 'newPasswordLabel'.tr();
  static String get sendResetCode => 'sendResetCode'.tr();
  static String get saveNewPassword => 'saveNewPassword'.tr();
  static String get passwordChanged => 'passwordChanged'.tr();
  static String get resetCodeInvalid => 'resetCodeInvalid'.tr();

  static String get resetLinkHint => 'resetLinkHint'.tr();
  static String get confirmPasswordLabel => 'confirmPasswordLabel'.tr();
  static String get passwordsDoNotMatch => 'passwordsDoNotMatch'.tr();
  static String get resetCodeSent => 'resetCodeSent'.tr();
  static String get resetCodeResend => 'resetCodeResend'.tr();
  static String get resetCodeResendIn => 'resetCodeResendIn'.tr();
  static String get resetCodeResent => 'resetCodeResent'.tr();
  static String get resetCodeRequired => 'resetCodeRequired'.tr();
  static String get resetLinkSent => 'resetLinkSent'.tr();

  static String get errorEnterValidNumber => 'errorEnterValidNumber'.tr();
  static String get errorNoAccountWithNumber => 'errorNoAccountWithNumber'.tr();
  static String get errorCannotAddSelf => 'errorCannotAddSelf'.tr();
  static String get errorAlreadyMember => 'errorAlreadyMember'.tr();
  static String get errorOnlyOwnerCanAdd => 'errorOnlyOwnerCanAdd'.tr();

  static String get statMembers => 'statMembers'.tr();
  static String get statAccountants => 'statAccountants'.tr();
  static String get statSince => 'statSince'.tr();

  static String get accountantProfile => 'accountantProfile'.tr();
  static String get accountNumberLine => 'accountNumberLine'.tr();
  static String get memberDetailsSection => 'memberDetailsSection'.tr();
  static String get memberActivitySection => 'memberActivitySection'.tr();
  static String get joinedAtLabel => 'joinedAtLabel'.tr();
  static String get addedByLabel => 'addedByLabel'.tr();
  static String get accountCreatedLabel => 'accountCreatedLabel'.tr();
  static String get statRecords => 'statRecords'.tr();
  static String get statTraders => 'statTraders'.tr();
  static String get statCollections => 'statCollections'.tr();
  static String get statOutgoings => 'statOutgoings'.tr();

  static String get memberCollectionsTitle => 'memberCollectionsTitle'.tr();
  static String get currencyEgp => 'currencyEgp'.tr();

  static String get memberCollectionsEmpty => 'memberCollectionsEmpty'.tr();
  static String get saveAndShare => 'saveAndShare'.tr();
  static String get shareOnly => 'shareOnly'.tr();
  static String get nothingToSaveToday => 'nothingToSaveToday'.tr();
  static String get dayCollections => 'dayCollections'.tr();
  static String get dayOutgoings => 'dayOutgoings'.tr();
  static String get dayNet => 'dayNet'.tr();
  static String get opsCount => 'opsCount'.tr();
  static String get noSavedDays => 'noSavedDays'.tr();
  static String get cycleCurrentNo => 'cycleCurrentNo'.tr();

  // Notifications
  static String get notifTitle => 'notifTitle'.tr();
  static String get notifReadAll => 'notifReadAll'.tr();
  static String get notifEmpty => 'notifEmpty'.tr();
  static String get notifLoadError => 'notifLoadError'.tr();
  static String get notifActionError => 'notifActionError'.tr();
  static String get notifApprove => 'notifApprove'.tr();
  static String get notifReject => 'notifReject'.tr();
  static String get notifApproved => 'notifApproved'.tr();
  static String get notifRejected => 'notifRejected'.tr();
  static String get notifMarkReadFailed => 'notifMarkReadFailed'.tr();
  static String get notifReadAllFailed => 'notifReadAllFailed'.tr();
  static String get notifNow => 'notifNow'.tr();
  static String get notifMinutesAgo => 'notifMinutesAgo'.tr();
  static String get notifHoursAgo => 'notifHoursAgo'.tr();
  static String get notifDaysAgo => 'notifDaysAgo'.tr();

  // Deleting a collection that created an automatic outgoing
  static String get deleteCollectionWithOutgoingConfirm =>
      'deleteCollectionWithOutgoingConfirm'.tr();
  static String get collectionDeletedWithOutgoing =>
      'collectionDeletedWithOutgoing'.tr();
}
