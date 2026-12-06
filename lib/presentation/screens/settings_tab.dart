import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'package:networking/core/constants/app_colors.dart';
import 'package:networking/core/constants/app_strings.dart';
import 'package:networking/core/services/subscription_service.dart';
import 'package:networking/core/utils/native_bridge.dart';
import 'package:networking/core/utils/settings_excel_codec.dart';
import 'package:networking/core/utils/sound_helper.dart';
import 'package:networking/data/models/settings_model.dart';
import 'package:networking/presentation/providers/settings_provider.dart';

class SettingsTab extends StatefulWidget {
  const SettingsTab({super.key});

  @override
  State<SettingsTab> createState() => _SettingsTabState();
}

class _SettingsTabState extends State<SettingsTab> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _urlCtrl;
  late TextEditingController _loginPathCtrl;
  late TextEditingController _logoutPathCtrl;
  late TextEditingController _startNumCtrl;
  late TextEditingController _maxAttemptsCtrl;
  late TextEditingController _delayCtrl;
  late TextEditingController _navTimeoutCtrl;
  late TextEditingController _postWaitCtrl;
  late TextEditingController _unbanRetriesCtrl;
  late TextEditingController _unbanCooldownCtrl;
  late TextEditingController _maxErrorsCtrl;
  late TextEditingController _usernameFieldCtrl;
  late TextEditingController _passwordFieldCtrl;
  late TextEditingController _customPasswordCtrl;

  bool _useWebView = true;
  bool _unbanOnError = true;
  bool _injectSaleem = true;
  bool _injectSaveUsername = true;
  bool _usePopupSubmit = true;
  bool _skipAlreadyTested = false;
  bool _autoLoginWithHuntedCards = false;
  bool _enableCardNotes = false;
  bool _enableExcelImportExport = false;
  bool _isApplyingSettings = false;

  // إعدادات أصوات التنبيهات والاهتزاز (نجاح الاصطياد + الفشل/الحظر)
  String _successSoundUri = '';
  String _successSoundName = SettingsModel.defaultSoundLabel;
  double _successSoundVolume = 1.0;
  bool _successSoundMuted = false;
  bool _successVibrationEnabled = true;

  String _errorSoundUri = '';
  String _errorSoundName = SettingsModel.defaultSoundLabel;
  double _errorSoundVolume = 1.0;
  bool _errorSoundMuted = false;
  bool _errorVibrationEnabled = true;

  bool _initialized = false;
  bool _isRefreshingSub = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      final s = context.read<SettingsProvider>().settings;
      _urlCtrl = TextEditingController(text: s.url);
      _loginPathCtrl = TextEditingController(text: s.loginPath);
      _logoutPathCtrl = TextEditingController(text: s.logoutPath);
      _startNumCtrl = TextEditingController(text: s.startNumber);
      _maxAttemptsCtrl = TextEditingController(text: s.maxAttempts.toString());
      _delayCtrl = TextEditingController(text: s.delayBetween.toString());
      _navTimeoutCtrl = TextEditingController(text: s.navTimeout.toString());
      _postWaitCtrl = TextEditingController(text: s.postNavWait.toString());
      _unbanRetriesCtrl = TextEditingController(
        text: s.unbanMaxRetries.toString(),
      );
      _unbanCooldownCtrl = TextEditingController(
        text: s.unbanCooldown.toString(),
      );
      _maxErrorsCtrl = TextEditingController(
        text: s.maxConsecutiveErrors.toString(),
      );
      _usernameFieldCtrl = TextEditingController(text: s.usernameField);
      _passwordFieldCtrl = TextEditingController(text: s.passwordField);
      _customPasswordCtrl = TextEditingController(text: s.customPassword);
      _useWebView = s.useWebView;
      _unbanOnError = s.unbanOnError;
      _injectSaleem = s.injectSaleem;
      _injectSaveUsername = s.injectSaveUsername;
      _usePopupSubmit = s.usePopupSubmit;
      _skipAlreadyTested = s.skipAlreadyTested;
      _autoLoginWithHuntedCards = s.autoLoginWithHuntedCards;
      _enableCardNotes = s.enableCardNotes;
      _enableExcelImportExport = s.enableExcelImportExport;
      _successSoundUri = s.successSoundUri;
      _successSoundName = s.successSoundName;
      _successSoundVolume = s.successSoundVolume;
      _successSoundMuted = s.successSoundMuted;
      _successVibrationEnabled = s.successVibrationEnabled;
      _errorSoundUri = s.errorSoundUri;
      _errorSoundName = s.errorSoundName;
      _errorSoundVolume = s.errorSoundVolume;
      _errorSoundMuted = s.errorSoundMuted;
      _errorVibrationEnabled = s.errorVibrationEnabled;

      // ربط التغييرات النصية لحظياً بـ SettingsProvider لضمان تطبيق أي تعديل فوراً
      void syncLive() {
        if (!mounted || _isApplyingSettings) return;
        final prov = context.read<SettingsProvider>();
        prov.updateSettings(
          _buildSettingsFromForm(prov.settings),
        );
      }

      for (final c in [
        _urlCtrl,
        _loginPathCtrl,
        _logoutPathCtrl,
        _startNumCtrl,
        _maxAttemptsCtrl,
        _delayCtrl,
        _navTimeoutCtrl,
        _postWaitCtrl,
        _unbanRetriesCtrl,
        _unbanCooldownCtrl,
        _maxErrorsCtrl,
        _usernameFieldCtrl,
        _passwordFieldCtrl,
        _customPasswordCtrl,
      ]) {
        c.addListener(syncLive);
      }

      _initialized = true;
    }
  }

  @override
  void dispose() {
    SoundHelper.stop();
    _urlCtrl.dispose();
    _loginPathCtrl.dispose();
    _logoutPathCtrl.dispose();
    _startNumCtrl.dispose();
    _maxAttemptsCtrl.dispose();
    _delayCtrl.dispose();
    _navTimeoutCtrl.dispose();
    _postWaitCtrl.dispose();
    _unbanRetriesCtrl.dispose();
    _unbanCooldownCtrl.dispose();
    _maxErrorsCtrl.dispose();
    _usernameFieldCtrl.dispose();
    _passwordFieldCtrl.dispose();
    _customPasswordCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settingsProv = context.watch<SettingsProvider>();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(12),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 960),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // بطاقة بيانات ترخيص واشتراك الجهاز (حقول للقراءة فقط)
                _buildSubscriptionCard(context),
                const SizedBox(height: 12),

                // بطاقة 0: نوع محرك الفحص (WebKit vs HTTP) وخيارات حقن الجافاسكريبت
                _buildSectionCard(
                  title: 'محرك الفحص وديناميكية صفحات الدخول (Captive Portal JS)',
                  icon: Icons.language,
                  children: [
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'استخدام محرك المتصفح التفاعلي (WebKit Engine)',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.help_outline, size: 19, color: AppColors.accent),
                            tooltip: 'شرح الخاصية',
                            onPressed: () => _showFieldHelpDialog(
                              context: context,
                              title: 'محرك المتصفح التفاعلي (WebKit Engine)',
                              description: 'يقوم بتشغيل محرك متصفح حقيقي في الخلفية لتنفيذ جافاسكريبت والتعامل مع صفحات الدخول المعقدة، مثل محرك Playwright في بايثون.',
                              impact: 'أساسي للبوابات التي تعتمد على أزرار JS ونوافذ منبثقة أو حماية ضد روبوتات الفحص البسيطة.',
                              example: 'مُفعل افتراضياً لتوفير أقصى توافقية مع شبكات المايكروتك.',
                            ),
                          ),
                        ],
                      ),
                      subtitle: const Text(
                        'مطابق بنسبة 100% لمحرك Playwright في بايثون؛ يقوم بمحاكاة النقر على الأزرار وتشغيل الجافاسكريبت.',
                        style: TextStyle(fontSize: 11, color: Colors.grey),
                      ),
                      value: _useWebView,
                      onChanged: (val) {
                        setState(() => _useWebView = val);
                        settingsProv.updateSettings(
                          settingsProv.settings.copyWith(useWebView: val),
                        );
                      },
                    ),
                    const Divider(height: 12),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'حقن واستدعاء دالة saleem()',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.help_outline, size: 19, color: AppColors.accent),
                            tooltip: 'شرح الخاصية',
                            onPressed: () => _showFieldHelpDialog(
                              context: context,
                              title: 'حقن واستدعاء دالة saleem()',
                              description: 'استدعاء دالة saleem() تلقائياً في صفحة الدخول قبل إرسال النموذج في بوابات المايكروتك الشائعة باليمن.',
                              impact: 'يسمح بتخطي التشفير الداخلي أو شروط التحقق في صفحات كروت الشبكة المعدلة.',
                              example: 'اتركه مفعلاً إذا كانت شبكتك تستخدم نظام سليم لتسجيل الدخول.',
                            ),
                          ),
                        ],
                      ),
                      subtitle: const Text(
                        'استدعاء دالة saleem() تلقائياً قبل إرسال النموذج في البوابات التي تعتمد عليها.',
                        style: TextStyle(fontSize: 11),
                      ),
                      value: _injectSaleem,
                      onChanged: _useWebView
                          ? (val) {
                              setState(() => _injectSaleem = val);
                              settingsProv.updateSettings(
                                settingsProv.settings.copyWith(
                                  injectSaleem: val,
                                ),
                              );
                            }
                          : null,
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'حقن واستدعاء دالة saveUsername()',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.help_outline, size: 19, color: AppColors.accent),
                            tooltip: 'شرح الخاصية',
                            onPressed: () => _showFieldHelpDialog(
                              context: context,
                              title: 'حقن واستدعاء دالة saveUsername()',
                              description: 'يقوم بحفظ رقم الكرت في الكوكيز أو التخزين المحلي لصفحة الشبكة كما تفعل الصفحة الأصلية.',
                              impact: 'يثبت جلسة الكرت ويمنع بعض البوابات من طلب تسجيل الدخول مراراً.',
                              example: 'مُفعل تلقائياً كأفضل ممارسة.',
                            ),
                          ),
                        ],
                      ),
                      subtitle: const Text(
                        'استدعاء دالة saveUsername() لحفظ اسم المستخدم في الكوكيز أو الحقل المخفي.',
                        style: TextStyle(fontSize: 11),
                      ),
                      value: _injectSaveUsername,
                      onChanged: _useWebView
                          ? (val) {
                              setState(() => _injectSaveUsername = val);
                              settingsProv.updateSettings(
                                settingsProv.settings.copyWith(
                                  injectSaveUsername: val,
                                ),
                              );
                            }
                          : null,
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'آلية التخطي عبر نافذة منبثقة (Popup Submit)',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.help_outline, size: 19, color: AppColors.accent),
                            tooltip: 'شرح الخاصية',
                            onPressed: () => _showFieldHelpDialog(
                              context: context,
                              title: 'إرسال النموذج عبر نافذة منبثقة (Popup Submit)',
                              description: 'يقوم بنقر زر العرض input[type="button"] أولاً ثم البحث عن زر الإرسال Submit داخل النافذة المنبثقة #popup.',
                              impact: 'ضروري للصفحات التي لا تملك زر إرسال مباشر في الواجهة الرئيسية وتخفيه داخل نافذة تأكيد أو شروط.',
                              example: 'إذا كانت صفحة شبكتك تفتح نافذة لتأكيد الدخول، اترك هذا الخيار مفعلاً.',
                            ),
                          ),
                        ],
                      ),
                      subtitle: Text(
                        _usePopupSubmit
                            ? 'الوضع الحالي: نقر input[type="button"] ثم إظهار #popup ونقر زر Submit بداخله.'
                            : 'الوضع الحالي: نقر زر Submit المباشر أسفل حقل Username مباشرة بدون Popup.',
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.accent,
                        ),
                      ),
                      value: _usePopupSubmit,
                      onChanged: _useWebView
                          ? (val) {
                              setState(() => _usePopupSubmit = val);
                              settingsProv.updateSettings(
                                settingsProv.settings.copyWith(
                                  usePopupSubmit: val,
                                ),
                              );
                            }
                          : null,
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // بطاقة 1: إعدادات الشبكة ومسارات البوابة
                _buildSectionCard(
                  title: 'إعدادات الشبكة ومسارات صفحة الدخول',
                  icon: Icons.wifi,
                  children: [
                    TextFormField(
                      controller: _urlCtrl,
                      decoration: InputDecoration(
                        labelText: 'رابط بوابة الدخول (URL) * (إلزامي)',
                        hintText: 'http://a.com أو http://10.0.0.1',
                        prefixIcon: const Icon(Icons.link),
                        suffixIcon: IconButton(
                          icon: const Icon(Icons.help_outline, size: 20, color: AppColors.accent),
                          tooltip: 'شرح الحقل وتأثيره',
                          onPressed: () => _showFieldHelpDialog(
                            context: context,
                            title: 'رابط بوابة الدخول (URL)',
                            description: 'عنوان الويب أو الآي بي (IP) الخاص بصفحة تسجيل الدخول لبوابة شبكة المايكروتك (Captive Portal).',
                            impact: 'يوجه محرك الفحص إلى صفحة الشبكة للتحقق من الاتصال وإرسال بيانات الكروت.',
                            example: 'http://a.com أو http://10.0.0.1 أو http://192.168.88.1',
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    _responsivePair(
                      context,
                      TextFormField(
                        controller: _loginPathCtrl,
                        decoration: InputDecoration(
                          labelText: 'مسار الدخول (LOGIN_PATH) *',
                          hintText: '/login',
                          suffixIcon: IconButton(
                            icon: const Icon(Icons.help_outline, size: 20, color: AppColors.accent),
                            tooltip: 'شرح الحقل وتأثيره',
                            onPressed: () => _showFieldHelpDialog(
                              context: context,
                              title: 'مسار تسجيل الدخول (LOGIN_PATH)',
                              description: 'المسار الملحق برابط الشبكة الذي يستقبل بيانات تسجيل الدخول وتتم عملية الـ POST إليه.',
                              impact: 'يحدد نقطة النهاية (Endpoint) التي تستقبل اسم المستخدم وكلمة المرور.',
                              example: '/login أو /login.html',
                            ),
                          ),
                        ),
                      ),
                      TextFormField(
                        controller: _logoutPathCtrl,
                        decoration: InputDecoration(
                          labelText: 'مسار الخروج (LOGOUT_PATH)',
                          hintText: '/logout',
                          suffixIcon: IconButton(
                            icon: const Icon(Icons.help_outline, size: 20, color: AppColors.accent),
                            tooltip: 'شرح الحقل وتأثيره',
                            onPressed: () => _showFieldHelpDialog(
                              context: context,
                              title: 'مسار تسجيل الخروج (LOGOUT_PATH)',
                              description: 'المسار المخصص لتسجيل الخروج الفوري بعد اصطياد الكرت بنجاح.',
                              impact: 'تحرير الكرت فوراً وضمان عدم حجز الجلسة أو استهلاك رصيد الكرت على هاتفك.',
                              example: '/logout',
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: _startNumCtrl,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: 'رقم كارت البداية (START_NUMBER) * (إلزامي)',
                        hintText: 'أدخل رقم كارت البداية (إلزامي لبدء الفحص)',
                        prefixIcon: const Icon(Icons.pin),
                        suffixIcon: IconButton(
                          icon: const Icon(Icons.help_outline, size: 20, color: AppColors.accent),
                          tooltip: 'شرح الحقل وتأثيره',
                          onPressed: () => _showFieldHelpDialog(
                            context: context,
                            title: 'رقم كارت البداية (START_NUMBER)',
                            description: 'الرقم الذي يبدأ منه المحرك عملية التخمين والفحص التتابعي والتصاعدي.',
                            impact: 'إلزامي؛ ينطلق منه العداد بزيادة رقمية (+1) مع الحفاظ على الأصفار البادئة.',
                            example: '201150001',
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // بطاقة 2: خيارات التوقيت والمحاولات
                _buildSectionCard(
                  title: 'إعدادات التوقيت والمحاولات',
                  icon: Icons.timer_outlined,
                  children: [
                    _responsivePair(
                      context,
                      TextFormField(
                        controller: _delayCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: InputDecoration(
                          labelText: 'الانتظار بين المحاولات (ثوانٍ) *',
                          hintText: '10.0',
                          suffixIcon: IconButton(
                            icon: const Icon(Icons.help_outline, size: 20, color: AppColors.accent),
                            tooltip: 'شرح الحقل وتأثيره',
                            onPressed: () => _showFieldHelpDialog(
                              context: context,
                              title: 'الانتظار بين المحاولات (DELAY_BETWEEN)',
                              description: 'المدة الزمنية بالثواني التي ينتظرها التطبيق بين كل محاولة فحص وأخرى.',
                              impact: 'حماية جوهرية لمنع جدار حماية راوتر المايكروتك من حظر الهاتف بسبب المحاولات المتتالية السريعة.',
                              example: 'القيمة الافتراضية الموصى بها هي 10.0 ثوانٍ (أو 15.0 في الشبكات الصارمة).',
                            ),
                          ),
                        ),
                      ),
                      TextFormField(
                        controller: _maxAttemptsCtrl,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: 'الحد الأقصى للمحاولات (0 = مستمر)',
                          hintText: '0',
                          suffixIcon: IconButton(
                            icon: const Icon(Icons.help_outline, size: 20, color: AppColors.accent),
                            tooltip: 'شرح الحقل وتأثيره',
                            onPressed: () => _showFieldHelpDialog(
                              context: context,
                              title: 'الحد الأقصى للمحاولات (MAX_ATTEMPTS)',
                              description: 'العدد الإجمالي للمحاولات قبل أن يتوقف الفحص تلقائياً.',
                              impact: 'عند تعيينه على 0 يعمل المحرك دون توقف حتى تضغط زر الإنهاء يدوياً.',
                              example: '0 (للفحص المستمر) أو 200 لإجراء 200 محاولة ثم التوقف.',
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    _responsivePair(
                      context,
                      TextFormField(
                        controller: _navTimeoutCtrl,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: 'مهلة الطلب (ms)',
                          hintText: '30000',
                          suffixIcon: IconButton(
                            icon: const Icon(Icons.help_outline, size: 20, color: AppColors.accent),
                            tooltip: 'شرح الحقل وتأثيره',
                            onPressed: () => _showFieldHelpDialog(
                              context: context,
                              title: 'مهلة انتظار الطلب (NAV_TIMEOUT)',
                              description: 'أقصى وقت بالمللي ثانية لانتظار رد السيرفر أو تحميل الصفحة قبل اعتبار المحاولة متعثرة.',
                              impact: 'يمنع التطبيق من التجمد في حالة بطء أو ثقل سيرفر الشبكة.',
                              example: '30000 (أي 30 ثانية).',
                            ),
                          ),
                        ),
                      ),
                      TextFormField(
                        controller: _postWaitCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: InputDecoration(
                          labelText: 'انتظار التحقق (ثوانٍ)',
                          hintText: '7.0',
                          suffixIcon: IconButton(
                            icon: const Icon(Icons.help_outline, size: 20, color: AppColors.accent),
                            tooltip: 'شرح الحقل وتأثيره',
                            onPressed: () => _showFieldHelpDialog(
                              context: context,
                              title: 'انتظار التحقق بعد الإرسال (POST_NAV_WAIT)',
                              description: 'مهلة زمنية بالثواني بعد إرسال النموذج لانتظار تحميل صفحة الحالة (Status) أو ظهور رسالة التنبيه.',
                              impact: 'يضمن قراءة الرد النهائي بدقة دون استعجال الحكم على الكرت.',
                              example: '7.0 ثوانٍ (أو 5.0 في الشبكات السريعة).',
                            ),
                          ),
                        ),
                      ),
                    ),
                    const Divider(height: 16),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'تخطي الكروت التي تم اختبارها مسبقاً',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.help_outline, size: 19, color: AppColors.accent),
                            tooltip: 'شرح الخاصية',
                            onPressed: () => _showFieldHelpDialog(
                              context: context,
                              title: 'تخطي الكروت المختبرة مسبقاً',
                              description: 'يقوم المحرك بالتحقق من قاعدة البيانات وتخطي أي رقم كرت تم اختباره مسبقاً (سواء نجح أو فشل) فوراً في قفزة واحدة.',
                              impact: 'يسرع وتيرة الفحص ويتفادى تضييع الوقت في إعادة فحص أرقام تم التأكد من عدم صلاحيتها.',
                              example: 'مفيد جداً عند استئناف الفحص في مجال أرقام تم فحص معظمه سابقاً.',
                            ),
                          ),
                        ],
                      ),
                      subtitle: const Text(
                        'تخطي أي كرت مسجل في قاعدة البيانات (سواء تم اصطياده بنجاح أو لم ينجح) والقفز للرقم التالي مباشرة لتسريع الفحص.',
                        style: TextStyle(fontSize: 11),
                      ),
                      value: _skipAlreadyTested,
                      activeColor: AppColors.primary,
                      onChanged: (val) {
                        if (val == null) return;
                        setState(() => _skipAlreadyTested = val);
                        settingsProv.updateSettings(
                          settingsProv.settings.copyWith(
                            skipAlreadyTested: val,
                          ),
                        );
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // بطاقة 3: إعدادات فك الحظر التلقائي وأدوات الشبكة
                _buildSectionCard(
                  title: 'إعدادات الأخطاء والواي فاي',
                  icon: Icons.security,
                  children: [
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'فك الحظر التلقائي عند خطأ الاتصال',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.help_outline, size: 19, color: AppColors.accent),
                            tooltip: 'شرح الخاصية',
                            onPressed: () => _showFieldHelpDialog(
                              context: context,
                              title: 'فك الحظر التلقائي عند الخطأ',
                              description: 'محاولة فك الحظر تلقائياً بتغيير عنوان MAC عشوائي جديد أو إعادة تشغيل محول الواي فاي عند انقطاع الرد من الراوتر.',
                              impact: 'يستعيد اتصال الهاتف بالشبكة ويواصل الفحص دون الحاجة لتدخلك يدوياً.',
                              example: 'مُفعل افتراضياً.',
                            ),
                          ),
                        ],
                      ),
                      subtitle: const Text(
                        'يقوم بمحاولة فك الحظر تلقائياً عند انقطاع الاستجابة من الراوتر.',
                        style: TextStyle(fontSize: 11),
                      ),
                      value: _unbanOnError,
                      onChanged: (val) {
                        setState(() => _unbanOnError = val);
                        settingsProv.updateSettings(
                          settingsProv.settings.copyWith(unbanOnError: val),
                        );
                      },
                    ),
                    const SizedBox(height: 8),
                    _responsivePair(
                      context,
                      TextFormField(
                        controller: _unbanRetriesCtrl,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: 'أقصى محاولات فك الحظر',
                          hintText: '3',
                          suffixIcon: IconButton(
                            icon: const Icon(Icons.help_outline, size: 20, color: AppColors.accent),
                            tooltip: 'شرح الحقل وتأثيره',
                            onPressed: () => _showFieldHelpDialog(
                              context: context,
                              title: 'أقصى محاولات فك الحظر المتتالية',
                              description: 'العدد الأقصى لمحاولات إعادة ضبط الماك وتجديد الاتصال قبل التوقف وإصدار تنبيه صوتي.',
                              impact: 'يحمي من الدخول في حلقة تكرار لانهائية إذا كانت الشبكة متوقفة بالكامل.',
                              example: '3 محاولات.',
                            ),
                          ),
                        ),
                      ),
                      TextFormField(
                        controller: _unbanCooldownCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: InputDecoration(
                          labelText: 'الانتظار بعد فك الحظر (ثوانٍ)',
                          hintText: '5.0',
                          suffixIcon: IconButton(
                            icon: const Icon(Icons.help_outline, size: 20, color: AppColors.accent),
                            tooltip: 'شرح الحقل وتأثيره',
                            onPressed: () => _showFieldHelpDialog(
                              context: context,
                              title: 'فترة التهدئة بعد فك الحظر',
                              description: 'المدة الزمنية بالثواني بعد تغيير الماك أو إعادة تشغيل الواي فاي لانتظار أخذ عنوان IP جديد من DHCP.',
                              impact: 'يمنع بدء الفحص قبل اكتمال الاتصال الفعلي بالراوتر.',
                              example: '5.0 ثوانٍ.',
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: _maxErrorsCtrl,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: 'الحد الأقصى للأخطاء المتتالية',
                        hintText: '10',
                        suffixIcon: IconButton(
                          icon: const Icon(Icons.help_outline, size: 20, color: AppColors.accent),
                          tooltip: 'شرح الحقل وتأثيره',
                          onPressed: () => _showFieldHelpDialog(
                            context: context,
                            title: 'الحد الأقصى للأخطاء المتتالية',
                            description: 'عدد مرات التعثر أو الأخطاء المتكررة على نفس الكرت التي تستدعي إطلاق التنبيه الصوتي ومحاولة فك الحظر.',
                            impact: 'يمنع الاستسلام عند انقطاع مؤقت ويكرر المحاولة على نفس الكرت حتى استلام نتيجة قطعية.',
                            example: '10 أخطاء.',
                          ),
                        ),
                      ),
                    ),
                    const Divider(height: 16),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        OutlinedButton.icon(
                          icon: const Icon(
                            Icons.settings_input_antenna,
                            size: 16,
                          ),
                          label: const Text(
                            'فتح إعدادات الواي فاي',
                            style: TextStyle(fontSize: 11),
                          ),
                          onPressed: () => NativeBridge.openWifiSettings(),
                        ),
                        OutlinedButton.icon(
                          icon: const Icon(
                            Icons.security_update_good,
                            size: 16,
                          ),
                          label: const Text(
                            'إعادة طلب أذونات التطبيق',
                            style: TextStyle(fontSize: 11),
                          ),
                          onPressed: () => NativeBridge.requestAppPermissions(),
                        ),
                        OutlinedButton.icon(
                          icon: const Icon(
                            Icons.battery_charging_full,
                            size: 16,
                            color: AppColors.success,
                          ),
                          label: const Text(
                            'استثناء قيود البطارية (Unrestricted)',
                            style: TextStyle(fontSize: 11),
                          ),
                          onPressed: () =>
                              NativeBridge.requestIgnoreBatteryOptimizations(),
                        ),
                        OutlinedButton.icon(
                          icon: const Icon(
                            Icons.folder_open_rounded,
                            size: 16,
                            color: AppColors.primary,
                          ),
                          label: const Text(
                            'إذن الوصول إلى الملفات (حفظ الإكسل)',
                            style: TextStyle(fontSize: 11),
                          ),
                          onPressed: () async {
                            final granted =
                                await NativeBridge.checkStoragePermission();
                            if (granted && context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    '✅ إذن الوصول إلى الملفات ممنوح ومفعل بالفعل!',
                                    style: TextStyle(fontFamily: 'Cairo'),
                                  ),
                                  backgroundColor: AppColors.success,
                                ),
                              );
                            } else {
                              await NativeBridge.requestStoragePermission();
                            }
                          },
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // بطاقة 4: تخصيص حقول النموذج
                _buildSectionCard(
                  title: 'تخصيص أسماء حقول تسجيل الدخول',
                  icon: Icons.text_fields,
                  children: [
                    _responsivePair(
                      context,
                      TextFormField(
                        controller: _usernameFieldCtrl,
                        decoration: InputDecoration(
                          labelText: 'اسم حقل المستخدم * (إلزامي)',
                          hintText: 'username',
                          suffixIcon: IconButton(
                            icon: const Icon(Icons.help_outline, size: 20, color: AppColors.accent),
                            tooltip: 'شرح الحقل وتأثيره',
                            onPressed: () => _showFieldHelpDialog(
                              context: context,
                              title: 'اسم حقل المستخدم (USERNAME_FIELD)',
                              description: 'الخاصية name لحقل إدخال اسم المستخدم في كود صفحة الدخول (HTML input name).',
                              impact: 'ضروري لتمكين المحرك من كتابة رقم الكرت في الموضع الصحيح بالصفحة.',
                              example: 'username في أغلب صفحات المايكروتك.',
                            ),
                          ),
                        ),
                      ),
                      TextFormField(
                        controller: _passwordFieldCtrl,
                        decoration: InputDecoration(
                          labelText: 'اسم حقل كلمة المرور (اختياري)',
                          hintText: 'password',
                          suffixIcon: IconButton(
                            icon: const Icon(Icons.help_outline, size: 20, color: AppColors.accent),
                            tooltip: 'شرح الحقل وتأثيره',
                            onPressed: () => _showFieldHelpDialog(
                              context: context,
                              title: 'اسم حقل كلمة المرور (PASSWORD_FIELD)',
                              description: 'الخاصية name لحقل كلمة المرور في كود صفحة الدخول (HTML input name).',
                              impact: 'يستخدم لتعبئة كلمة المرور إذا كانت الصفحة تتطلب إرسال حقل كلمة مرور منفصل.',
                              example: 'password',
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: _customPasswordCtrl,
                      decoration: InputDecoration(
                        labelText: 'كلمة مرور مخصصة (اختياري)',
                        hintText: 'اتركها فارغة لاستخدام رقم الكرت تلقائياً',
                        suffixIcon: IconButton(
                          icon: const Icon(Icons.help_outline, size: 20, color: AppColors.accent),
                          tooltip: 'شرح الحقل وتأثيره',
                          onPressed: () => _showFieldHelpDialog(
                            context: context,
                            title: 'كلمة المرور المخصصة (CUSTOM_PASSWORD)',
                            description: 'كلمة مرور ثابتة تُرسل مع كل محاولة فحص بدلاً من استخدام رقم الكرت نفسه ككلمة مرور.',
                            impact: 'في معظم شبكات المايكروتك بنظام الكروت، يكون رقم الكرت هو اسم المستخدم وكلمة المرور معاً، لذلك يُترك هذا الحقل فارغاً تلقائياً. أدخل قيمة هنا فقط إذا كانت شبكتك تفرض كلمة مرور موحدة وثابتة لكافة الكروت.',
                            example: 'اتركه فارغاً للاعتماد على رقم الكرت تلقائياً.',
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // بطاقة 5: الاتصال التلقائي بالكروت المصطادة (Auto-Login Queue)
                _buildSectionCard(
                  title: 'الاتصال التلقائي بالكروت المصطادة (Auto-Login)',
                  icon: Icons.autorenew_rounded,
                  children: [
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      activeColor: AppColors.primary,
                      title: Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'الاتصال التلقائي بالكروت المصطادة عند انتهاء الرصيد أو الخروج',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(
                              Icons.help_outline,
                              size: 19,
                              color: AppColors.accent,
                            ),
                            tooltip: 'شرح الخاصية وتأثيرها',
                            onPressed: () => _showFieldHelpDialog(
                              context: context,
                              icon: Icons.autorenew_rounded,
                              title:
                                  'الاتصال التلقائي بالكروت المصطادة (Auto-Login)',
                              description:
                                  'عند انتهاء رصيد الكرت الحالي أو تسجيل الخروج من شبكة المايكروتك (ظهور إشعار Sign in to Wi-Fi network)، يقوم التطبيق فوراً بتسجيل الدخول تلقائياً بأول كرت متاح حسب ترتيب أولوية الاتصال التلقائي.',
                              impact:
                                  '• عند تفعيل هذا الخيار سيظهر تبويب ثالث في قسم الكروت باسم "أولوية الاتصال التلقائي" لترتيب الكروت غير المستخدمة.\n• تتوقف هذه الآلية تماماً أثناء عمل محرك الفحص والاصطياد.\n• يتم تحويل الكرت الذي تم الاتصال به تلقائياً إلى حالة "مستخدم"، وإذا كان منتهياً ينتقل للكرت الذي يليه بالترتيب.',
                              example:
                                  'يمكنك ترتيب أولوية الكروت بالسحب والإفلات من تبويب الكروت > أولوية الاتصال التلقائي.',
                            ),
                          ),
                        ],
                      ),
                      subtitle: const Text(
                        'يعمل فقط عند توفر كروت مصطادة غير مستخدمة وعند توقف الفحص والاصطياد، ويحول الكرت المتصل إلى مستخدم تلقائياً.',
                        style: TextStyle(fontSize: 11),
                      ),
                      value: _autoLoginWithHuntedCards,
                      onChanged: (val) {
                        final v = val ?? false;
                        setState(() => _autoLoginWithHuntedCards = v);
                        final updated = settingsProv.settings.copyWith(
                          autoLoginWithHuntedCards: v,
                        );
                        settingsProv.saveSettings(updated);
                      },
                    ),
                    const Divider(height: 16),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      activeColor: AppColors.primary,
                      title: Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'تمكين ملاحظات الكرت',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(
                              Icons.help_outline,
                              size: 19,
                              color: AppColors.accent,
                            ),
                            tooltip: 'شرح الخاصية وتأثيرها',
                            onPressed: () => _showFieldHelpDialog(
                              context: context,
                              icon: Icons.edit_note_rounded,
                              title: 'تمكين ملاحظات الكرت',
                              description:
                                  'عند تفعيل هذا الخيار يمكنك إضافة وتعديل ملاحظات مخصصة لكل كرت في قائمة الكروت المصطادة عبر النقر المطول على الكرت، كما ستظهر الملاحظات المكتوبة داخل بطاقة الكرت.',
                              impact:
                                  'عند إيقاف هذا الخيار يتم إخفاء الملاحظات وخيار تعديلها للحفاظ على بساطة القائمة، دون حذف الملاحظات المحفوظة مسبقاً.',
                              example:
                                  'مثل كتابة فئة الكرت أو اسم الشبكة أو الشخص الذي أعطيته الكرت.',
                            ),
                          ),
                        ],
                      ),
                      subtitle: const Text(
                        'السماح بكتابة ملاحظات لكل كرت من قائمة النقر المطول وإظهارها داخل قائمة الكروت المصطادة.',
                        style: TextStyle(fontSize: 11),
                      ),
                      value: _enableCardNotes,
                      onChanged: (val) {
                        final v = val ?? false;
                        setState(() => _enableCardNotes = v);
                        final updated = settingsProv.settings.copyWith(
                          enableCardNotes: v,
                        );
                        settingsProv.saveSettings(updated);
                      },
                    ),
                    const Divider(height: 16),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      activeColor: AppColors.primary,
                      title: Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'تمكين استيراد وتصدير الكروت (Excel)',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(
                              Icons.help_outline,
                              size: 19,
                              color: AppColors.accent,
                            ),
                            tooltip: 'شرح الخاصية وتأثيرها',
                            onPressed: () => _showFieldHelpDialog(
                              context: context,
                              icon: Icons.table_chart_rounded,
                              title: 'تمكين استيراد وتصدير الكروت (Excel)',
                              description:
                                  'عند تفعيل هذا الخيار يظهر في تبويب الكروت المصطادة زرا تصدير واستيراد الكروت بصيغة ملفات Excel (.xlsx) بنفس ترتيب الأعمدة الستة (رقم الكرت، الرابط، التاريخ، الوقت، مستخدم، حالة التوافر).',
                              impact:
                                  'عند إيقاف هذا الخيار يتم إخفاء زري تصدير واستيراد ملفات Excel من تبويب الكروت للحفاظ على بساطة الواجهة.',
                              example:
                                  'مفيد لعمل نسخة احتياطية من كروتك أو نقلها بين أجهزتك عبر ملف Excel.',
                            ),
                          ),
                        ],
                      ),
                      subtitle: const Text(
                        'إظهار زري تصدير واستيراد الكروت عبر ملفات Excel (.xlsx) في تبويب الكروت المصطادة.',
                        style: TextStyle(fontSize: 11),
                      ),
                      value: _enableExcelImportExport,
                      onChanged: (val) {
                        final v = val ?? false;
                        setState(() => _enableExcelImportExport = v);
                        final updated = settingsProv.settings.copyWith(
                          enableExcelImportExport: v,
                        );
                        settingsProv.saveSettings(updated);
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // بطاقة 6: إعدادات أصوات التنبيهات والاهتزاز
                _buildAlertSoundsSection(context, settingsProv),
                const SizedBox(height: 12),

                // بطاقة 7: النسخ الاحتياطي ونقل الإعدادات عبر Excel
                _buildSectionCard(
                  title: 'النسخ الاحتياطي ونقل الإعدادات (Excel)',
                  icon: Icons.import_export_rounded,
                  children: [
                    const Text(
                      'يمكنك تصدير كافة إعدادات التطبيق الحالية إلى ملف Excel (.xlsx) أو استيراد ملف إعدادات محفوظ مسبقاً لتطبيقه فوراً.',
                      style: TextStyle(fontSize: 11.5, color: Colors.grey),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.primary,
                              side: BorderSide(
                                color: AppColors.primary.withValues(alpha: 0.6),
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 10),
                            ),
                            icon: const Icon(Icons.file_download, size: 19),
                            label: const Text(
                              'تصدير الإعدادات',
                              style: TextStyle(
                                fontFamily: 'Cairo',
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            onPressed: () => _handleSettingsExcelExport(
                              context,
                              settingsProv,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.success,
                              side: BorderSide(
                                color: AppColors.success.withValues(alpha: 0.6),
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 10),
                            ),
                            icon: const Icon(Icons.file_upload, size: 19),
                            label: const Text(
                              'استيراد الإعدادات',
                              style: TextStyle(
                                fontFamily: 'Cairo',
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            onPressed: () => _handleSettingsExcelImport(
                              context,
                              settingsProv,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // أزرار الحفظ واستعادة الافتراضيات
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        onPressed: () {
                          final updated = _buildSettingsFromForm(
                            settingsProv.settings,
                          );
                          settingsProv.saveSettings(updated);
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'تم حفظ وتفعيل كافة الإعدادات بنجاح في قاعدة البيانات 💾',
                                style: TextStyle(fontFamily: 'Cairo'),
                              ),
                            ),
                          );
                        },
                        icon: const Icon(Icons.save),
                        label: const Text(
                          AppStrings.btnSaveSettings,
                          style: TextStyle(
                            fontFamily: 'Cairo',
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        onPressed: () async {
                          await settingsProv.restoreDefaults();
                          _applySettingsToForm(settingsProv.settings);

                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'تمت استعادة الإعدادات الافتراضية بنجاح ↺',
                                style: TextStyle(fontFamily: 'Cairo'),
                              ),
                            ),
                          );
                        },
                        child: const Text(
                          'الافتراضية',
                          style: TextStyle(fontFamily: 'Cairo'),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 48),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAlertSoundsSection(
    BuildContext context,
    SettingsProvider settingsProv,
  ) {
    return _buildSectionCard(
      title: 'إعدادات أصوات التنبيهات والاهتزاز',
      icon: Icons.notifications_active_outlined,
      children: [
        _buildAlertProfileBox(
          context: context,
          title: 'تنبيه نجاح الاصطياد',
          subtitle: 'يُستخدم عند اصطياد كرت صحيح أو نجاح الاتصال التلقائي',
          icon: Icons.check_circle_outline_rounded,
          accentColor: AppColors.success,
          isError: false,
          soundUri: _successSoundUri,
          soundName: _successSoundName,
          volume: _successSoundVolume,
          muted: _successSoundMuted,
          vibrationEnabled: _successVibrationEnabled,
          onSoundSelected: (uri, name) {
            setState(() {
              _successSoundUri = uri;
              _successSoundName = name;
            });
            settingsProv.saveSettings(
              settingsProv.settings.copyWith(
                successSoundUri: uri,
                successSoundName: name,
              ),
            );
          },
          onVolumeChanged: (vol) {
            setState(() {
              _successSoundVolume = vol;
              if (vol > 0 && _successSoundMuted) {
                _successSoundMuted = false;
              }
            });
          },
          onVolumeChangeEnd: (vol) {
            final unmuted = vol > 0 ? false : _successSoundMuted;
            setState(() {
              _successSoundVolume = vol;
              _successSoundMuted = unmuted;
            });
            settingsProv.saveSettings(
              settingsProv.settings.copyWith(
                successSoundVolume: vol,
                successSoundMuted: unmuted,
              ),
            );
            SoundHelper.previewAlert(
              isError: false,
              soundUri: _successSoundUri,
              volume: vol,
              muted: unmuted,
              vibrate: false,
            );
          },
          onMuteToggled: () {
            final nextMuted = !_successSoundMuted;
            setState(() => _successSoundMuted = nextMuted);
            if (nextMuted) {
              SoundHelper.stop();
            }
            settingsProv.saveSettings(
              settingsProv.settings.copyWith(successSoundMuted: nextMuted),
            );
          },
          onVibrationChanged: (val) {
            setState(() => _successVibrationEnabled = val);
            settingsProv.saveSettings(
              settingsProv.settings.copyWith(successVibrationEnabled: val),
            );
          },
          onPreview: () {
            SoundHelper.previewAlert(
              isError: false,
              soundUri: _successSoundUri,
              volume: _successSoundVolume,
              muted: _successSoundMuted,
              vibrate: _successVibrationEnabled,
            );
          },
        ),
        const SizedBox(height: 12),
        _buildAlertProfileBox(
          context: context,
          title: 'تنبيه الفشل أو الحظر',
          subtitle: 'يُستخدم عند تكرار الأخطاء/الحظر أو تغير شبكة الواي فاي',
          icon: Icons.warning_amber_rounded,
          accentColor: AppColors.danger,
          isError: true,
          soundUri: _errorSoundUri,
          soundName: _errorSoundName,
          volume: _errorSoundVolume,
          muted: _errorSoundMuted,
          vibrationEnabled: _errorVibrationEnabled,
          onSoundSelected: (uri, name) {
            setState(() {
              _errorSoundUri = uri;
              _errorSoundName = name;
            });
            settingsProv.saveSettings(
              settingsProv.settings.copyWith(
                errorSoundUri: uri,
                errorSoundName: name,
              ),
            );
          },
          onVolumeChanged: (vol) {
            setState(() {
              _errorSoundVolume = vol;
              if (vol > 0 && _errorSoundMuted) {
                _errorSoundMuted = false;
              }
            });
          },
          onVolumeChangeEnd: (vol) {
            final unmuted = vol > 0 ? false : _errorSoundMuted;
            setState(() {
              _errorSoundVolume = vol;
              _errorSoundMuted = unmuted;
            });
            settingsProv.saveSettings(
              settingsProv.settings.copyWith(
                errorSoundVolume: vol,
                errorSoundMuted: unmuted,
              ),
            );
            SoundHelper.previewAlert(
              isError: true,
              soundUri: _errorSoundUri,
              volume: vol,
              muted: unmuted,
              vibrate: false,
            );
          },
          onMuteToggled: () {
            final nextMuted = !_errorSoundMuted;
            setState(() => _errorSoundMuted = nextMuted);
            if (nextMuted) {
              SoundHelper.stop();
            }
            settingsProv.saveSettings(
              settingsProv.settings.copyWith(errorSoundMuted: nextMuted),
            );
          },
          onVibrationChanged: (val) {
            setState(() => _errorVibrationEnabled = val);
            settingsProv.saveSettings(
              settingsProv.settings.copyWith(errorVibrationEnabled: val),
            );
          },
          onPreview: () {
            SoundHelper.previewAlert(
              isError: true,
              soundUri: _errorSoundUri,
              volume: _errorSoundVolume,
              muted: _errorSoundMuted,
              vibrate: _errorVibrationEnabled,
            );
          },
        ),
      ],
    );
  }

  Widget _buildAlertProfileBox({
    required BuildContext context,
    required String title,
    required String subtitle,
    required IconData icon,
    required Color accentColor,
    required bool isError,
    required String soundUri,
    required String soundName,
    required double volume,
    required bool muted,
    required bool vibrationEnabled,
    required void Function(String uri, String name) onSoundSelected,
    required ValueChanged<double> onVolumeChanged,
    required ValueChanged<double> onVolumeChangeEnd,
    required VoidCallback onMuteToggled,
    required ValueChanged<bool> onVibrationChanged,
    required VoidCallback onPreview,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final effectivePercent = muted ? 0 : (volume * 100).round();

    return Material(
      color: accentColor.withValues(alpha: isDark ? 0.08 : 0.04),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: accentColor.withValues(alpha: 0.28),
          width: 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 18, color: accentColor),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 13.5,
                        fontWeight: FontWeight.bold,
                        color: accentColor,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 10.5,
                        color: Colors.grey,
                      ),
                    ),
                  ],
                ),
              ),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: accentColor,
                  side: BorderSide(color: accentColor.withValues(alpha: 0.5)),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                icon: const Icon(Icons.play_arrow_rounded, size: 17),
                label: const Text(
                  'معاينة',
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 11.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                onPressed: onPreview,
              ),
            ],
          ),
          const SizedBox(height: 10),

          // اختيار نغمة التنبيه من أصوات النظام
          InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => _showSystemSoundPicker(
              context: context,
              title: 'اختيار صوت $title',
              isError: isError,
              currentUri: soundUri,
              currentVolume: volume,
              accentColor: accentColor,
              onSelected: onSoundSelected,
            ),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.05)
                    : Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: Theme.of(context).dividerColor.withValues(alpha: 0.25),
                ),
              ),
              child: Row(
                children: [
                  Icon(Icons.music_note_rounded, size: 19, color: accentColor),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'نغمة التنبيه المختارة',
                          style: TextStyle(
                            fontFamily: 'Cairo',
                            fontSize: 10.5,
                            color: Colors.grey,
                          ),
                        ),
                        Text(
                          soundName.trim().isNotEmpty
                              ? soundName
                              : SettingsModel.defaultSoundLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'Cairo',
                            fontSize: 12.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Text(
                    'تغيير',
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 11.5,
                      color: AppColors.primary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(width: 2),
                  const Icon(
                    Icons.chevron_left_rounded,
                    size: 18,
                    color: AppColors.primary,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),

          // شريط التحكم بمستوى الصوت + زر الكتم
          Row(
            children: [
              IconButton(
                tooltip: muted ? 'إلغاء الكتم' : 'كتم الصوت',
                icon: Icon(
                  muted
                      ? Icons.volume_off_rounded
                      : (volume < 0.5
                            ? Icons.volume_down_rounded
                            : Icons.volume_up_rounded),
                  color: muted ? AppColors.danger : accentColor,
                  size: 22,
                ),
                onPressed: onMuteToggled,
              ),
              Expanded(
                child: Slider(
                  value: muted ? 0.0 : volume.clamp(0.0, 1.0),
                  min: 0.0,
                  max: 1.0,
                  divisions: 20,
                  activeColor: muted ? Colors.grey : accentColor,
                  label: muted ? 'مكتوم' : '$effectivePercent%',
                  onChanged: onVolumeChanged,
                  onChangeEnd: onVolumeChangeEnd,
                ),
              ),
              SizedBox(
                width: 48,
                child: Text(
                  muted ? 'مكتوم' : '$effectivePercent%',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 11.5,
                    fontWeight: FontWeight.bold,
                    color: muted ? AppColors.danger : accentColor,
                  ),
                ),
              ),
            ],
          ),

          // تفعيل / إلغاء تفعيل الاهتزاز
          SwitchListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 4),
            dense: true,
            activeThumbColor: accentColor,
            secondary: Icon(
              Icons.vibration_rounded,
              size: 19,
              color: vibrationEnabled ? accentColor : Colors.grey,
            ),
            title: const Text(
              'تفعيل الاهتزاز عند التنبيه',
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 12.5,
                fontWeight: FontWeight.bold,
              ),
            ),
            value: vibrationEnabled,
            onChanged: onVibrationChanged,
          ),
        ],
      ),
      ),
    );
  }

  Future<void> _showSystemSoundPicker({
    required BuildContext context,
    required String title,
    required bool isError,
    required String currentUri,
    required double currentVolume,
    required Color accentColor,
    required void Function(String uri, String name) onSelected,
  }) async {
    String selectedUri = currentUri;
    String selectedName = currentUri.isEmpty
        ? SettingsModel.defaultSoundLabel
        : '';
    String searchQuery = '';

    final soundsFuture = NativeBridge.getSystemNotificationSounds();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) {
        final keyboardInset = MediaQuery.viewInsetsOf(sheetCtx).bottom;
        final navBarInset = MediaQuery.viewPaddingOf(sheetCtx).bottom;
        return Padding(
          padding: EdgeInsets.only(bottom: keyboardInset),
          child: DraggableScrollableSheet(
            initialChildSize: 0.72,
            minChildSize: 0.45,
            maxChildSize: 0.92,
            expand: false,
            builder: (ctx, scrollController) {
              return StatefulBuilder(
                builder: (ctx, setSheetState) {
                  return SafeArea(
                    top: false,
                    bottom: true,
                    minimum: EdgeInsets.only(
                      bottom: navBarInset > 0 ? 12 : 16,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                      child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          margin: const EdgeInsets.only(bottom: 12),
                          decoration: BoxDecoration(
                            color: Colors.grey.withValues(alpha: 0.4),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                      Row(
                        children: [
                          Icon(
                            Icons.library_music_rounded,
                            color: accentColor,
                            size: 22,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              title,
                              style: const TextStyle(
                                fontFamily: 'Cairo',
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'إيقاف المعاينة',
                            icon: const Icon(Icons.stop_circle_outlined),
                            onPressed: () => SoundHelper.stop(),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        decoration: InputDecoration(
                          hintText: 'ابحث في أصوات النظام...',
                          prefixIcon: const Icon(Icons.search, size: 20),
                          isDense: true,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onChanged: (val) {
                          setSheetState(() => searchQuery = val.trim());
                        },
                      ),
                      const SizedBox(height: 10),
                      Expanded(
                        child: FutureBuilder<List<Map<String, String>>>(
                          future: soundsFuture,
                          builder: (ctx, snapshot) {
                            final systemSounds = snapshot.data ?? const [];
                            if (selectedName.isEmpty && selectedUri.isNotEmpty) {
                              for (final item in systemSounds) {
                                if (item['uri'] == selectedUri) {
                                  selectedName =
                                      item['title'] ??
                                      SettingsModel.defaultSoundLabel;
                                  break;
                                }
                              }
                            }

                            final filteredSounds = searchQuery.isEmpty
                                ? systemSounds
                                : systemSounds
                                      .where(
                                        (s) => (s['title'] ?? '')
                                            .toLowerCase()
                                            .contains(
                                              searchQuery.toLowerCase(),
                                            ),
                                      )
                                      .toList();

                            return ListView(
                              controller: scrollController,
                              children: [
                                // الخيار الأول دائماً: الصوت الافتراضي المدمج في التطبيق
                                ListTile(
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  selected: selectedUri.isEmpty,
                                  selectedTileColor: accentColor.withValues(
                                    alpha: 0.12,
                                  ),
                                  leading: Icon(
                                    selectedUri.isEmpty
                                        ? Icons.radio_button_checked_rounded
                                        : Icons.radio_button_off_rounded,
                                    color: selectedUri.isEmpty
                                        ? accentColor
                                        : Colors.grey,
                                  ),
                                  title: const Text(
                                    SettingsModel.defaultSoundLabel,
                                    style: TextStyle(
                                      fontFamily: 'Cairo',
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  subtitle: Text(
                                    isError
                                        ? 'الصوت الحالي المدمج للفشل والحظر (alert_error.mp3)'
                                        : 'الصوت الحالي المدمج لنجاح الاصطياد (alert.mp3)',
                                    style: const TextStyle(
                                      fontFamily: 'Cairo',
                                      fontSize: 10.5,
                                    ),
                                  ),
                                  trailing: Icon(
                                    Icons.volume_up_rounded,
                                    size: 18,
                                    color: accentColor,
                                  ),
                                  onTap: () {
                                    setSheetState(() {
                                      selectedUri = '';
                                      selectedName =
                                          SettingsModel.defaultSoundLabel;
                                    });
                                    SoundHelper.previewAlert(
                                      isError: isError,
                                      soundUri: '',
                                      volume: currentVolume > 0
                                          ? currentVolume
                                          : 1.0,
                                      muted: false,
                                      vibrate: false,
                                    );
                                  },
                                ),
                                const Divider(height: 16),
                                if (snapshot.connectionState ==
                                    ConnectionState.waiting)
                                  const Padding(
                                    padding: EdgeInsets.all(24),
                                    child: Center(
                                      child: CircularProgressIndicator(),
                                    ),
                                  )
                                else if (filteredSounds.isEmpty)
                                  Padding(
                                    padding: const EdgeInsets.all(20),
                                    child: Text(
                                      systemSounds.isEmpty
                                          ? 'لا تتوفر قائمة أصوات النظام على هذه المنصة؛ يمكنك استخدام الصوت الافتراضي للتطبيق.'
                                          : 'لا توجد نغمات مطابقة للبحث.',
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        fontFamily: 'Cairo',
                                        fontSize: 12,
                                        color: Colors.grey,
                                      ),
                                    ),
                                  )
                                else
                                  ...filteredSounds.map((sound) {
                                    final uri = sound['uri'] ?? '';
                                    final name = sound['title'] ?? 'نغمة نظام';
                                    final isSelected = selectedUri == uri;
                                    return ListTile(
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      selected: isSelected,
                                      selectedTileColor: accentColor.withValues(
                                        alpha: 0.12,
                                      ),
                                      leading: Icon(
                                        isSelected
                                            ? Icons.radio_button_checked_rounded
                                            : Icons.radio_button_off_rounded,
                                        color: isSelected
                                            ? accentColor
                                            : Colors.grey,
                                      ),
                                      title: Text(
                                        name,
                                        style: TextStyle(
                                          fontFamily: 'Cairo',
                                          fontSize: 12.5,
                                          fontWeight: isSelected
                                              ? FontWeight.bold
                                              : FontWeight.normal,
                                        ),
                                      ),
                                      trailing: Icon(
                                        Icons.play_arrow_rounded,
                                        size: 19,
                                        color: isSelected
                                            ? accentColor
                                            : Colors.grey,
                                      ),
                                      onTap: () {
                                        setSheetState(() {
                                          selectedUri = uri;
                                          selectedName = name;
                                        });
                                        SoundHelper.previewAlert(
                                          isError: isError,
                                          soundUri: uri,
                                          volume: currentVolume > 0
                                              ? currentVolume
                                              : 1.0,
                                          muted: false,
                                          vibrate: false,
                                        );
                                      },
                                    );
                                  }),
                              ],
                            );
                          },
                        ),
                      ),
                      const Divider(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(vertical: 12),
                              ),
                              onPressed: () {
                                SoundHelper.stop();
                                Navigator.pop(sheetCtx);
                              },
                              child: const Text(
                                'إلغاء',
                                style: TextStyle(fontFamily: 'Cairo'),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            flex: 2,
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: accentColor,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(vertical: 12),
                              ),
                              icon: const Icon(Icons.check_rounded, size: 18),
                              label: const Text(
                                'اعتماد النغمة المختارة',
                                style: TextStyle(
                                  fontFamily: 'Cairo',
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              onPressed: () {
                                SoundHelper.stop();
                                final finalName = selectedUri.isEmpty
                                    ? SettingsModel.defaultSoundLabel
                                    : (selectedName.isNotEmpty
                                          ? selectedName
                                          : SettingsModel.defaultSoundLabel);
                                onSelected(selectedUri, finalName);
                                Navigator.pop(sheetCtx);
                              },
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
                },
              );
            },
          ),
        );
      },
    );

    await SoundHelper.stop();
  }

  void _showFieldHelpDialog({
    required BuildContext context,
    required String title,
    required String description,
    required String impact,
    String? example,
    IconData icon = Icons.info_outline,
  }) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
        contentPadding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: AppColors.primary, size: 22),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHelpSection(
                title: 'ما هي هذه الخاصية؟',
                content: description,
                color: AppColors.primary,
                icon: Icons.lightbulb_outline,
              ),
              const SizedBox(height: 12),
              _buildHelpSection(
                title: 'التأثير أثناء الفحص',
                content: impact,
                color: AppColors.accent,
                icon: Icons.tune,
              ),
              if (example != null && example.isNotEmpty) ...[
                const SizedBox(height: 12),
                _buildHelpSection(
                  title: 'مثال أو القيمة الموصى بها',
                  content: example,
                  color: AppColors.success,
                  icon: Icons.tips_and_updates_outlined,
                ),
              ],
            ],
          ),
        ),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
            ),
            onPressed: () => Navigator.pop(ctx),
            child: const Text(
              'حسناً، فهمت',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHelpSection({
    required String title,
    required String content,
    required Color color,
    required IconData icon,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.25), width: 0.8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: color),
              const SizedBox(width: 6),
              Text(
                title,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            content,
            style: const TextStyle(
              fontSize: 12,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _responsivePair(BuildContext context, Widget first, Widget second) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 560) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [first, const SizedBox(height: 10), second],
          );
        }

        return Row(
          children: [
            Expanded(child: first),
            const SizedBox(width: 12),
            Expanded(child: second),
          ],
        );
      },
    );
  }

  Widget _buildSectionCard({
    required String title,
    required IconData icon,
    required List<Widget> children,
  }) {
    return Card(
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 18, color: AppColors.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: AppColors.primary,
                    ),
                  ),
                ),
              ],
            ),
            const Divider(height: 16),
            ...children,
          ],
        ),
      ),
    );
  }

  Widget _buildSubscriptionCard(BuildContext context) {
    final sub = SubscriptionService.instance.getLocalSubscription();
    final statusColor = sub?.isAvailable == true
        ? AppColors.success
        : (sub?.isPending == true ? AppColors.warning : AppColors.danger);
    final statusText = sub?.isAvailable == true
        ? 'متاح 🟢 (نشط ومعتمد)'
        : (sub?.isPending == true
            ? 'قيد الانتظار ⏳'
            : (sub?.isStopped == true ? 'متوقف 🚫' : 'غير مسجل ⚪'));

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: AppColors.primary.withValues(alpha: 0.25),
          width: 1.2,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.verified_user_rounded,
                    size: 20,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'بيانات ترخيص واشتراك الجهاز',
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: AppColors.primary,
                        ),
                      ),
                      Text(
                        'حقول للقراءة فقط - مسجلة في السيرفر الرسمي',
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 10.5,
                          color: Colors.grey,
                        ),
                      ),
                    ],
                  ),
                ),
                // زر تحديث بيانات الاشتراك من السيرفر
                IconButton(
                  tooltip: 'تحديث بيانات الاشتراك من السيرفر',
                  icon: _isRefreshingSub
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(
                          Icons.refresh_rounded,
                          size: 20,
                          color: AppColors.primary,
                        ),
                  onPressed: _isRefreshingSub
                      ? null
                      : () async {
                          setState(() => _isRefreshingSub = true);
                          try {
                            final updated = await SubscriptionService.instance
                                .checkSubscription(forceRefresh: true);
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'تم تحديث بيانات الاشتراك بنجاح (الحالة: ${updated.status})',
                                    style: const TextStyle(fontFamily: 'Cairo'),
                                  ),
                                  backgroundColor: updated.isAvailable
                                      ? AppColors.success
                                      : AppColors.warning,
                                ),
                              );
                            }
                          } catch (e) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'تعذر تحديث الاشتراك: $e',
                                    style: const TextStyle(fontFamily: 'Cairo'),
                                  ),
                                  backgroundColor: AppColors.danger,
                                ),
                              );
                            }
                          } finally {
                            if (mounted) {
                              setState(() => _isRefreshingSub = false);
                            }
                          }
                        },
                ),
              ],
            ),
            const Divider(height: 20),

            // معرف الجهاز
            _buildReadOnlyField(
              context: context,
              label: 'معرف الجهاز الفريد (Device ID)',
              value: sub?.deviceId ?? '',
              icon: Icons.phone_android_rounded,
              canCopy: true,
              helperText: 'معرف الأمان المشفر المعتمد لدى السيرفر',
            ),

            // الاسم الكامل ورقم الهاتف
            Row(
              children: [
                Expanded(
                  child: _buildReadOnlyField(
                    context: context,
                    label: 'الاسم الكامل للمشترك',
                    value: sub?.fullName ?? '',
                    icon: Icons.person_rounded,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildReadOnlyField(
                    context: context,
                    label: 'رقم الهاتف المسجل',
                    value: sub?.phoneNumber ?? '',
                    icon: Icons.phone_rounded,
                    canCopy: true,
                  ),
                ),
              ],
            ),

            // رقم الطلب وحالة الاشتراك
            Row(
              children: [
                Expanded(
                  child: _buildReadOnlyField(
                    context: context,
                    label: 'رقم طلب الاشتراك (Request ID)',
                    value: sub?.requestId ?? '',
                    icon: Icons.receipt_long_rounded,
                    canCopy: true,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildReadOnlyField(
                    context: context,
                    label: 'حالة الاشتراك',
                    value: statusText,
                    icon: Icons.info_outline_rounded,
                    valueColor: statusColor,
                  ),
                ),
              ],
            ),

            // نوع الحصة والكروت المسموحة
            Row(
              children: [
                Expanded(
                  child: _buildReadOnlyField(
                    context: context,
                    label: 'نظام ونوع الحصة (Limit Type)',
                    value: sub?.isDaily == true
                        ? 'تجدد يومي (Daily Quota)'
                        : 'إجمالي الحساب (Lifetime)',
                    icon: Icons.all_inclusive_rounded,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildReadOnlyField(
                    context: context,
                    label: 'الكروت المسموح اصطيادها',
                    value: '${sub?.allowedCards ?? 0} كرت',
                    icon: Icons.filter_9_plus_rounded,
                  ),
                ),
              ],
            ),

            // الكروت المصطادة والرصيد المتبقي
            Row(
              children: [
                Expanded(
                  child: _buildReadOnlyField(
                    context: context,
                    label: sub?.isDaily == true
                        ? 'المصطادة اليوم (${sub?.cardsHuntedToday ?? 0})'
                        : 'إجمالي المصطادة (${sub?.totalCardsHunted ?? 0})',
                    value:
                        '${sub?.isDaily == true ? sub?.cardsHuntedToday ?? 0 : sub?.totalCardsHunted ?? 0} كرت',
                    icon: Icons.check_circle_outline_rounded,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildReadOnlyField(
                    context: context,
                    label: 'الرصيد المتبقي المتاح',
                    value: '${sub?.remainingCards ?? 0} كرت',
                    icon: Icons.account_balance_wallet_outlined,
                    valueColor: (sub?.remainingCards ?? 0) > 0
                        ? AppColors.success
                        : AppColors.danger,
                  ),
                ),
              ],
            ),

            // إصدار التطبيق ورقم البناء
            _buildReadOnlyField(
              context: context,
              label: 'إصدار التطبيق وحماية الأمان',
              value:
                  'v${SubscriptionService.currentAppVersion} (Build ${SubscriptionService.currentVersionCode}) - محمي ضد الـ Downgrade',
              icon: Icons.security_rounded,
              valueColor: AppColors.primary,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildReadOnlyField({
    required BuildContext context,
    required String label,
    required String value,
    required IconData icon,
    bool canCopy = false,
    Color? valueColor,
    String? helperText,
  }) {
    final displayVal = value.trim().isNotEmpty ? value.trim() : 'غير متوفر';
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextFormField(
        key: ValueKey('readonly_${label}_$value'),
        initialValue: displayVal,
        readOnly: true,
        style: TextStyle(
          fontFamily: 'Cairo',
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          color: valueColor,
        ),
        decoration: InputDecoration(
          labelText: label,
          labelStyle: const TextStyle(fontFamily: 'Cairo', fontSize: 11.5),
          helperText: helperText,
          helperStyle: const TextStyle(fontFamily: 'Cairo', fontSize: 9.5),
          prefixIcon: Icon(icon, size: 19, color: AppColors.primary),
          suffixIcon: canCopy && value.trim().isNotEmpty
              ? IconButton(
                  icon: const Icon(
                    Icons.copy_rounded,
                    size: 17,
                    color: AppColors.accent,
                  ),
                  tooltip: 'نسخ $label',
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: value.trim()));
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          'تم نسخ $label بنجاح',
                          style: const TextStyle(fontFamily: 'Cairo'),
                        ),
                        duration: const Duration(seconds: 2),
                      ),
                    );
                  },
                )
              : null,
          filled: true,
          fillColor: Theme.of(context).brightness == Brightness.dark
              ? Colors.white.withValues(alpha: 0.05)
              : Colors.black.withValues(alpha: 0.03),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(
              color: Theme.of(context).dividerColor.withValues(alpha: 0.2),
            ),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(
              color: Theme.of(context).dividerColor.withValues(alpha: 0.2),
            ),
          ),
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        ),
      ),
    );
  }

  SettingsModel _buildSettingsFromForm(SettingsModel current) {
    return current.copyWith(
      url: _urlCtrl.text.trim().isNotEmpty ? _urlCtrl.text.trim() : 'http://a.com',
      loginPath: _loginPathCtrl.text.trim().isNotEmpty
          ? _loginPathCtrl.text.trim()
          : '/login',
      logoutPath: _logoutPathCtrl.text.trim().isNotEmpty
          ? _logoutPathCtrl.text.trim()
          : '/logout',
      startNumber: _startNumCtrl.text.trim(),
      maxAttempts: int.tryParse(_maxAttemptsCtrl.text.trim()) ?? 0,
      delayBetween: double.tryParse(_delayCtrl.text.trim()) ?? 10.0,
      navTimeout: int.tryParse(_navTimeoutCtrl.text.trim()) ?? 30000,
      postNavWait: double.tryParse(_postWaitCtrl.text.trim()) ?? 7.0,
      unbanOnError: _unbanOnError,
      unbanMaxRetries: int.tryParse(_unbanRetriesCtrl.text.trim()) ?? 3,
      unbanCooldown: double.tryParse(_unbanCooldownCtrl.text.trim()) ?? 5.0,
      maxConsecutiveErrors: int.tryParse(_maxErrorsCtrl.text.trim()) ?? 10,
      usernameField: _usernameFieldCtrl.text.trim().isNotEmpty
          ? _usernameFieldCtrl.text.trim()
          : 'username',
      passwordField: _passwordFieldCtrl.text.trim().isNotEmpty
          ? _passwordFieldCtrl.text.trim()
          : 'password',
      customPassword: _customPasswordCtrl.text.trim(),
      useWebView: _useWebView,
      injectSaleem: _injectSaleem,
      injectSaveUsername: _injectSaveUsername,
      usePopupSubmit: _usePopupSubmit,
      skipAlreadyTested: _skipAlreadyTested,
      autoLoginWithHuntedCards: _autoLoginWithHuntedCards,
      enableCardNotes: _enableCardNotes,
      enableExcelImportExport: _enableExcelImportExport,
      successSoundUri: _successSoundUri,
      successSoundName: _successSoundName,
      successSoundVolume: _successSoundVolume,
      successSoundMuted: _successSoundMuted,
      successVibrationEnabled: _successVibrationEnabled,
      errorSoundUri: _errorSoundUri,
      errorSoundName: _errorSoundName,
      errorSoundVolume: _errorSoundVolume,
      errorSoundMuted: _errorSoundMuted,
      errorVibrationEnabled: _errorVibrationEnabled,
    );
  }

  void _applySettingsToForm(SettingsModel s) {
    _isApplyingSettings = true;
    try {
      _urlCtrl.text = s.url;
      _loginPathCtrl.text = s.loginPath;
      _logoutPathCtrl.text = s.logoutPath;
      _startNumCtrl.text = s.startNumber;
      _maxAttemptsCtrl.text = s.maxAttempts.toString();
      _delayCtrl.text = s.delayBetween.toString();
      _navTimeoutCtrl.text = s.navTimeout.toString();
      _postWaitCtrl.text = s.postNavWait.toString();
      _unbanRetriesCtrl.text = s.unbanMaxRetries.toString();
      _unbanCooldownCtrl.text = s.unbanCooldown.toString();
      _maxErrorsCtrl.text = s.maxConsecutiveErrors.toString();
      _usernameFieldCtrl.text = s.usernameField;
      _passwordFieldCtrl.text = s.passwordField;
      _customPasswordCtrl.text = s.customPassword;
    } finally {
      _isApplyingSettings = false;
    }

    setState(() {
      _useWebView = s.useWebView;
      _unbanOnError = s.unbanOnError;
      _injectSaleem = s.injectSaleem;
      _injectSaveUsername = s.injectSaveUsername;
      _usePopupSubmit = s.usePopupSubmit;
      _skipAlreadyTested = s.skipAlreadyTested;
      _autoLoginWithHuntedCards = s.autoLoginWithHuntedCards;
      _enableCardNotes = s.enableCardNotes;
      _enableExcelImportExport = s.enableExcelImportExport;
      _successSoundUri = s.successSoundUri;
      _successSoundName = s.successSoundName;
      _successSoundVolume = s.successSoundVolume;
      _successSoundMuted = s.successSoundMuted;
      _successVibrationEnabled = s.successVibrationEnabled;
      _errorSoundUri = s.errorSoundUri;
      _errorSoundName = s.errorSoundName;
      _errorSoundVolume = s.errorSoundVolume;
      _errorSoundMuted = s.errorSoundMuted;
      _errorVibrationEnabled = s.errorVibrationEnabled;
    });
  }

  Future<void> _handleSettingsExcelExport(
    BuildContext context,
    SettingsProvider settingsProv,
  ) async {
    final currentSnapshot = _buildSettingsFromForm(settingsProv.settings);
    final ok = await settingsProv.exportSettingsToExcel(currentSnapshot);
    if (!context.mounted) return;

    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            '❌ تعذر تصدير ملف الإعدادات إلى Excel',
            style: TextStyle(fontFamily: 'Cairo'),
          ),
          backgroundColor: AppColors.danger,
        ),
      );
      return;
    }

    final exportData = settingsProv.lastExportResult ?? {};
    final fileName =
        exportData['fileName']?.toString() ?? 'Network_Hunter_Settings.xlsx';
    final displayFolder = exportData['displayFolder']?.toString() ??
        'الملفات > التنزيلات (Download) > Network_Hunter';
    final filePath = exportData['filePath']?.toString() ?? '';
    final sharePath = exportData['sharePath']?.toString() ?? filePath;
    final count = exportData['exportedCount'] ?? 0;
    const excelMime =
        'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Row(
          children: [
            Icon(Icons.check_circle_rounded, color: AppColors.success, size: 24),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'تم تصدير الإعدادات بنجاح',
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'تم حفظ ($count) إعداداً في ملف Excel:',
              style: const TextStyle(fontFamily: 'Cairo', fontSize: 13),
            ),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '📄 $fileName',
                    style: const TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '📁 $displayFolder',
                    style: const TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 11,
                      color: Colors.grey,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          if (sharePath.isNotEmpty)
            TextButton.icon(
              icon: const Icon(Icons.share, size: 17),
              label: const Text('مشاركة', style: TextStyle(fontFamily: 'Cairo')),
              onPressed: () {
                NativeBridge.shareFile(
                  path: sharePath,
                  mimeType: excelMime,
                  title: 'مشاركة ملف إعدادات التطبيق',
                );
              },
            ),
          if (filePath.isNotEmpty)
            OutlinedButton.icon(
              icon: const Icon(Icons.open_in_new, size: 17),
              label: const Text('فتح', style: TextStyle(fontFamily: 'Cairo')),
              onPressed: () {
                NativeBridge.openFile(path: filePath, mimeType: excelMime);
              },
            ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx),
            child: const Text('حسناً', style: TextStyle(fontFamily: 'Cairo')),
          ),
        ],
      ),
    );
  }

  Future<void> _handleSettingsExcelImport(
    BuildContext context,
    SettingsProvider settingsProv,
  ) async {
    final pickRes = await NativeBridge.pickExcelFile();
    if (!context.mounted) return;

    if (pickRes['cancelled'] == true) return;
    if (pickRes['success'] != true || pickRes['bytes'] == null) {
      final err =
          pickRes['error']?.toString() ?? 'تعذر اختيار أو قراءة ملف الإكسل';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('❌ $err', style: const TextStyle(fontFamily: 'Cairo')),
          backgroundColor: AppColors.danger,
        ),
      );
      return;
    }

    final rawBytes = pickRes['bytes'];
    final Uint8List bytes = rawBytes is Uint8List
        ? rawBytes
        : Uint8List.fromList(List<int>.from(rawBytes as List));
    final fileName =
        pickRes['fileName']?.toString() ?? 'Network_Hunter_Settings.xlsx';

    final preview = settingsProv.previewSettingsExcelImport(
      bytes: bytes,
      fileName: fileName,
    );

    if (preview.hasError) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '⚠️ ${preview.errorMessage}',
            style: const TextStyle(fontFamily: 'Cairo'),
          ),
          backgroundColor: AppColors.warning,
        ),
      );
      return;
    }

    final confirmed = await _showSettingsImportPreviewDialog(context, preview);
    if (confirmed != true || !context.mounted) return;

    await settingsProv.saveSettings(preview.mergedSettings);
    _applySettingsToForm(preview.mergedSettings);

    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '✅ تم استيراد وتطبيق (${preview.recognizedCount}) إعداداً بنجاح (${preview.changedCount} تغيّر)!',
          style: const TextStyle(fontFamily: 'Cairo'),
        ),
        backgroundColor: AppColors.success,
      ),
    );
  }

  Future<bool?> _showSettingsImportPreviewDialog(
    BuildContext context,
    SettingsExcelImportPreview preview,
  ) {
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Row(
          children: [
            Icon(Icons.upload_file_rounded, color: AppColors.primary, size: 24),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'معاينة استيراد الإعدادات',
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '📄 الملف: ${preview.fileName}',
              style: const TextStyle(
                fontFamily: 'Cairo',
                fontSize: 12.5,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            _buildImportStatRow(
              'إعدادات تم التعرف عليها',
              '${preview.recognizedCount}',
              AppColors.primary,
            ),
            _buildImportStatRow(
              'إعدادات ستتغير قيمتها',
              '${preview.changedCount}',
              AppColors.success,
            ),
            if (preview.ignoredRowCount > 0)
              _buildImportStatRow(
                'صفوف غير معروفة (سيتم تجاهلها)',
                '${preview.ignoredRowCount}',
                AppColors.warning,
              ),
            const SizedBox(height: 10),
            const Text(
              'سيتم استبدال الإعدادات الحالية بالقيم المستوردة وحفظها فوراً في قاعدة البيانات.',
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 11.5,
                color: Colors.grey,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء', style: TextStyle(fontFamily: 'Cairo')),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.success,
              foregroundColor: Colors.white,
            ),
            icon: const Icon(Icons.check_rounded, size: 18),
            label: const Text(
              'تأكيد واستيراد الإعدادات',
              style: TextStyle(
                fontFamily: 'Cairo',
                fontWeight: FontWeight.bold,
              ),
            ),
            onPressed: () => Navigator.pop(ctx, true),
          ),
        ],
      ),
    );
  }

  Widget _buildImportStatRow(String label, String value, Color color) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(fontFamily: 'Cairo', fontSize: 12.5),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              value,
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 12.5,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
