<?xml version="1.0" encoding="utf-8"?>
<!DOCTYPE TS>
<!--
  ar-flow.ts - the Arabic we supply for the Calamares strings a person actually meets.

  Why this file exists: upstream's Arabic catalogue (lang/calamares_ar.ts, v3.3.14) is 374 of 871
  strings finished, 42.9%. The rest fall back to English, including lines a user cannot miss, such as
  "There are no partitions to install on." on the partition page.

  We do not try to reach 100% of an 871-string file. We cover the flow: welcome, locale, keyboard,
  partition, the user step, and the dialogs those pages raise. Everything here is checked by
  scripts/installer/build-ar.sh, which merges this file into upstream's catalogue and fails if any entry
  below is missing or left unfinished after the merge.

  Rules for adding an entry: the <source> must match upstream's byte for byte, including its HTML
  entities, or the merge will not find it and the gate will say so.

  Known and out of reach from a catalogue: the execution page's "Toggle log" tool button.
  src/libcalamaresui/viewpages/ExecutionViewStep.cpp:104 passes the literal straight to
  QToolBar::addAction without tr(), so lupdate never extracted it and no catalogue can translate it.
  It is an icon-only button, so the English text is not drawn on screen; the icon has no label.
  Making it Arabic needs the Calamares source patch step, not an entry here.
-->
<TS version="2.1" language="ar">
  <context>
    <name>WelcomePage</name>
    <message>
      <source>About %1 Setup</source>
      <translation>حول تثبيت %1</translation>
    </message>
    <message>
      <source>About %1 Installer</source>
      <translation>حول مثبّت %1</translation>
    </message>
  </context>

  <context>
    <name>LocalePage</name>
    <message>
      <source>&amp;Change…</source>
      <translation>&amp;تغيير…</translation>
    </message>
  </context>

  <context>
    <name>Page_Keyboard</name>
    <message>
      <source>Keyboard model:</source>
      <translation>طراز لوحة المفاتيح:</translation>
    </message>
    <message>
      <source>Switch Keyboard:</source>
      <translation>تبديل لوحة المفاتيح:</translation>
    </message>
  </context>

  <context>
    <name>PartitionViewStep</name>
    <message>
      <source>Gathering system information…</source>
      <translation>جارٍ جمع معلومات النظام…</translation>
    </message>
    <message>
      <source>There are no partitions to install on.</source>
      <translation>لا توجد أقسام يمكن التثبيت عليها.</translation>
    </message>
    <message>
      <source>has at least one disk device available.</source>
      <translation>يتوفر قرص واحد على الأقل.</translation>
    </message>
    <message>
      <source>Create a swap file.</source>
      <translation>إنشاء ملف مبادلة (swap).</translation>
    </message>
    <message>
      <source>Unsafe partition actions are enabled.</source>
      <translation>إجراءات الأقسام غير الآمنة مُفعّلة.</translation>
    </message>
    <message>
      <source>&lt;strong&gt;Erase&lt;/strong&gt; disk and install %1</source>
      <translation>&lt;strong&gt;امسح&lt;/strong&gt; القرص وثبّت %1</translation>
    </message>
    <message>
      <source>&lt;strong&gt;Replace&lt;/strong&gt; a partition with %1</source>
      <translation>&lt;strong&gt;استبدل&lt;/strong&gt; قسمًا بـ %1</translation>
    </message>
    <message>
      <source>&lt;strong&gt;Manual&lt;/strong&gt; partitioning</source>
      <translation>تقسيم &lt;strong&gt;يدوي&lt;/strong&gt;</translation>
    </message>
    <message>
      <source>Install %1 &lt;strong&gt;alongside&lt;/strong&gt; another operating system</source>
      <translation>ثبّت %1 &lt;strong&gt;إلى جانب&lt;/strong&gt; نظام تشغيل آخر</translation>
    </message>
    <message>
      <source>Disk &lt;strong&gt;%1&lt;/strong&gt; (%2)</source>
      <translation>القرص &lt;strong&gt;%1&lt;/strong&gt; (%2)</translation>
    </message>
  </context>

  <context>
    <name>PartitionPage</name>
    <message>
      <source>Cre&amp;ate</source>
      <translation>إنش&amp;اء</translation>
    </message>
    <message>
      <source>I&amp;nstall boot loader on:</source>
      <translation>ثبّت مُحمّل الإقلاع على:</translation>
    </message>
    <message>
      <source>Can not create new partition</source>
      <translation>لا يمكن إنشاء قسم جديد</translation>
    </message>
    <message>
      <source>New Volume Group</source>
      <translation>مجموعة أحجام جديدة</translation>
    </message>
  </context>

  <context>
    <name>ChoicePage</name>
    <message>
      <source>No swap</source>
      <translation>بدون مبادلة</translation>
    </message>
    <message>
      <source>Reuse swap</source>
      <translation>أعد استخدام المبادلة</translation>
    </message>
    <message>
      <source>Swap (no Hibernate)</source>
      <translation>مبادلة (بدون إسبات)</translation>
    </message>
    <message>
      <source>Swap (with Hibernate)</source>
      <translation>مبادلة (مع الإسبات)</translation>
    </message>
    <message>
      <source>Swap to file</source>
      <translation>مبادلة في ملف</translation>
    </message>
  </context>

  <context>
    <name>Page_UserSetup</name>
    <message>
      <source>Your Full Name</source>
      <translation>اسمك الكامل</translation>
    </message>
    <message>
      <source>login</source>
      <translation>اسم الدخول</translation>
    </message>
    <message>
      <source>Computer Name</source>
      <translation>اسم الحاسوب</translation>
    </message>
    <message>
      <source>Password</source>
      <translation>كلمة المرور</translation>
    </message>
    <message>
      <source>Repeat Password</source>
      <translation>أعد كتابة كلمة المرور</translation>
    </message>
    <message>
      <source>Require strong passwords.</source>
      <translation>اشترط كلمات مرور قوية.</translation>
    </message>
    <message>
      <source>Use Active Directory</source>
      <translation>استخدم Active Directory</translation>
    </message>
  </context>

  <context>
    <name>PartitionModel</name>
    <message>
      <source>New Partition</source>
      <translation>قسم جديد</translation>
    </message>
    <message>
      <source>File System Label</source>
      <translation>تسمية نظام الملفات</translation>
    </message>
  </context>

  <context>
    <name>CreatePartitionDialog</name>
    <message>
      <source>Label for the filesystem</source>
      <translation>تسمية نظام الملفات</translation>
    </message>
    <message>
      <source>FS Label:</source>
      <translation>تسمية نظام الملفات:</translation>
    </message>
  </context>
  <context>
    <name>ChoicePage</name>
    <message>
      <source>This storage device already has an operating system on it, but the partition table &lt;strong&gt;%1&lt;/strong&gt; is different from the needed &lt;strong&gt;%2&lt;/strong&gt;.&lt;br/&gt;</source>
      <translation>هذا القرص يحتوي بالفعل على نظام تشغيل، لكن جدول الأقسام &lt;strong&gt;%1&lt;/strong&gt; يختلف عن المطلوب &lt;strong&gt;%2&lt;/strong&gt;.&lt;br/&gt;</translation>
    </message>
    <message>
      <source>This storage device has one of its partitions &lt;strong&gt;mounted&lt;/strong&gt;.</source>
      <translation>أحد أقسام هذا القرص &lt;strong&gt;مُوصَّل&lt;/strong&gt; حاليًا.</translation>
    </message>
    <message>
      <source>This storage device is a part of an &lt;strong&gt;inactive RAID&lt;/strong&gt; device.</source>
      <translation>هذا القرص جزء من جهاز &lt;strong&gt;RAID غير مُفعّل&lt;/strong&gt;.</translation>
    </message>
  </context>

  <context>
    <name>Page_UserSetup</name>
    <message>
      <source>When this box is checked, password-strength checking is done and you will not be able to use a weak password.</source>
      <translation>عند تحديد هذا المربع يُفحص قوة كلمة المرور، ولن تتمكن من استخدام كلمة مرور ضعيفة.</translation>
    </message>
    <message>
      <source>Password:</source>
      <translation>كلمة المرور:</translation>
    </message>
    <message>
      <source>Domain:</source>
      <translation>النطاق:</translation>
    </message>
    <message>
      <source>Domain Administrator:</source>
      <translation>مسؤول النطاق:</translation>
    </message>
    <message>
      <source>IP Address (optional):</source>
      <translation>عنوان IP (اختياري):</translation>
    </message>
  </context>

  <context>
    <name>UsersPage</name>
    <message>
      <source>&lt;small&gt;If more than one person will use this computer, you can create multiple accounts after setup.&lt;/small&gt;</source>
      <translation>&lt;small&gt;إذا كان أكثر من شخص سيستخدم هذا الحاسوب، يمكنك إنشاء حسابات إضافية بعد الإعداد.&lt;/small&gt;</translation>
    </message>
    <message>
      <source>&lt;small&gt;If more than one person will use this computer, you can create multiple accounts after installation.&lt;/small&gt;</source>
      <translation>&lt;small&gt;إذا كان أكثر من شخص سيستخدم هذا الحاسوب، يمكنك إنشاء حسابات إضافية بعد التثبيت.&lt;/small&gt;</translation>
    </message>
  </context>

  <context>
    <name>PartitionPage</name>
    <message>
      <source>Resize Volume Group</source>
      <translation>تغيير حجم مجموعة الأحجام</translation>
    </message>
    <message>
      <source>Deactivate Volume Group</source>
      <translation>تعطيل مجموعة الأحجام</translation>
    </message>
    <message>
      <source>Remove Volume Group</source>
      <translation>إزالة مجموعة الأحجام</translation>
    </message>
    <message>
      <source>The partition table on %1 already has %2 primary partitions, and no more can be added. Please remove one primary partition and add an extended partition, instead.</source>
      <translation>يحتوي جدول الأقسام على %1 بالفعل على %2 من الأقسام الأساسية، ولا يمكن إضافة المزيد. أزل قسمًا أساسيًا وأضف قسمًا ممتدًا بدلًا منه.</translation>
    </message>
  </context>

  <context>
    <name>CreatePartitionDialog</name>
    <message>
      <source>LVM LV name</source>
      <translation>اسم وحدة LVM المنطقية</translation>
    </message>
    <message>
      <source>Mountpoint must start with a &lt;tt&gt;/&lt;/tt&gt;.</source>
      <translation>يجب أن تبدأ نقطة التوصيل بـ &lt;tt&gt;/&lt;/tt&gt;.</translation>
    </message>
  </context>

  <context>
    <name>PartitionViewStep</name>
    <message>
      <source>Install %1 &lt;strong&gt;alongside&lt;/strong&gt; another operating system on disk &lt;strong&gt;%2&lt;/strong&gt; (%3)</source>
      <translation>ثبّت %1 &lt;strong&gt;إلى جانب&lt;/strong&gt; نظام تشغيل آخر على القرص &lt;strong&gt;%2&lt;/strong&gt; (%3)</translation>
    </message>
    <message>
      <source>&lt;strong&gt;Erase&lt;/strong&gt; disk &lt;strong&gt;%2&lt;/strong&gt; (%3) and install %1</source>
      <translation>&lt;strong&gt;امسح&lt;/strong&gt; القرص &lt;strong&gt;%2&lt;/strong&gt; (%3) وثبّت %1</translation>
    </message>
    <message>
      <source>&lt;strong&gt;Replace&lt;/strong&gt; a partition on disk &lt;strong&gt;%2&lt;/strong&gt; (%3) with %1</source>
      <translation>&lt;strong&gt;استبدل&lt;/strong&gt; قسمًا على القرص &lt;strong&gt;%2&lt;/strong&gt; (%3) بـ %1</translation>
    </message>
    <message>
      <source>&lt;strong&gt;Manual&lt;/strong&gt; partitioning on disk &lt;strong&gt;%1&lt;/strong&gt; (%2)</source>
      <translation>تقسيم &lt;strong&gt;يدوي&lt;/strong&gt; على القرص &lt;strong&gt;%1&lt;/strong&gt; (%2)</translation>
    </message>
    <message>
      <source>No partitions will be changed.</source>
      <translation>لن يُغيَّر أي قسم.</translation>
    </message>
    <message>
      <source>The filesystem must be mounted on &lt;strong&gt;%1&lt;/strong&gt;.</source>
      <translation>يجب توصيل نظام الملفات على &lt;strong&gt;%1&lt;/strong&gt;.</translation>
    </message>
    <message>
      <source>The filesystem must have type FAT32.</source>
      <translation>يجب أن يكون نوع نظام الملفات FAT32.</translation>
    </message>
    <message>
      <source>The filesystem must have flag &lt;strong&gt;%1&lt;/strong&gt; set.</source>
      <translation>يجب ضبط العلامة &lt;strong&gt;%1&lt;/strong&gt; على نظام الملفات.</translation>
    </message>
    <message>
      <source>The filesystem must be at least %1 MiB in size.</source>
      <translation>يجب ألا يقل حجم نظام الملفات عن %1 ميجابايت.</translation>
    </message>
    <message>
      <source>The minimum recommended size for the filesystem is %1 MiB.</source>
      <translation>أصغر حجم موصى به لنظام الملفات هو %1 ميجابايت.</translation>
    </message>
    <message>
      <source>EFI system partition configured incorrectly</source>
      <translation>قسم نظام EFI مُهيأ بشكل غير صحيح</translation>
    </message>
    <message>
      <source>EFI system partition recommendation</source>
      <translation>توصية بشأن قسم نظام EFI</translation>
    </message>
    <message>
      <source>You can continue without setting up an EFI system partition but your system may fail to start.</source>
      <translation>يمكنك المتابعة دون إعداد قسم نظام EFI، لكن قد يفشل إقلاع النظام.</translation>
    </message>
    <message>
      <source>You can continue with this EFI system partition configuration but your system may fail to start.</source>
      <translation>يمكنك المتابعة بهذا الإعداد لقسم نظام EFI، لكن قد يفشل إقلاع النظام.</translation>
    </message>
    <message>
      <source>Boot partition not encrypted</source>
      <translation>قسم الإقلاع غير مشفّر</translation>
    </message>
  </context>
  <context>
    <name>CreatePartitionDialog</name>
    <message>
      <source> MiB</source>
      <translation> ميجابايت</translation>
    </message>
  </context>

  <context>
    <name>PartitionViewStep</name>
    <message>
      <source>Partitioning is configured to &lt;b&gt;always&lt;/b&gt; fail.</source>
      <translation>إعدادات التقسيم مضبوطة على الفشل &lt;b&gt;دائمًا&lt;/b&gt;.</translation>
    </message>
    <message>
      <source>An EFI system partition is necessary to start %1.&lt;br/&gt;&lt;br/&gt;To configure an EFI system partition, go back and select or create a suitable filesystem.</source>
      <translation>قسم نظام EFI ضروري لإقلاع %1.&lt;br/&gt;&lt;br/&gt;لإعداد قسم نظام EFI، ارجع واختر أو أنشئ نظام ملفات مناسبًا.</translation>
    </message>
    <message>
      <source>An EFI system partition is necessary to start %1.&lt;br/&gt;&lt;br/&gt;The EFI system partition does not meet recommendations. It is recommended to go back and select or create a suitable filesystem.</source>
      <translation>قسم نظام EFI ضروري لإقلاع %1.&lt;br/&gt;&lt;br/&gt;قسم نظام EFI الحالي لا يطابق التوصيات. يُنصح بالرجوع واختيار أو إنشاء نظام ملفات مناسب.</translation>
    </message>
    <message>
      <source>Option to use GPT on BIOS</source>
      <translation>خيار استخدام GPT على أنظمة BIOS</translation>
    </message>
    <message>
      <source>A GPT partition table is the best option for all systems. This installer supports such a setup for BIOS systems too.&lt;br/&gt;&lt;br/&gt;To configure a GPT partition table on BIOS, (if not done so already) go back and set the partition table to GPT, next create a 8 MB unformatted partition with the &lt;strong&gt;%2&lt;/strong&gt; flag enabled.&lt;br/&gt;&lt;br/&gt;An unformatted 8 MB partition is necessary to start %1 on a BIOS system with GPT.</source>
      <translation>جدول أقسام GPT هو الخيار الأفضل لكل الأنظمة، ويدعم هذا المثبّت هذا الإعداد على أنظمة BIOS أيضًا.&lt;br/&gt;&lt;br/&gt;لإعداد جدول أقسام GPT على BIOS، (إن لم تكن فعلت ذلك) ارجع واضبط جدول الأقسام على GPT، ثم أنشئ قسمًا غير مُهيأ بحجم 8 ميجابايت مع تمكين العلامة &lt;strong&gt;%2&lt;/strong&gt;.&lt;br/&gt;&lt;br/&gt;القسم غير المُهيأ بحجم 8 ميجابايت ضروري لإقلاع %1 على نظام BIOS بجدول GPT.</translation>
    </message>
    <message>
      <source>A separate boot partition was set up together with an encrypted root partition, but the boot partition is not encrypted.&lt;br/&gt;&lt;br/&gt;There are security concerns with this kind of setup, because important system files are kept on an unencrypted partition.&lt;br/&gt;You may continue if you wish, but filesystem unlocking will happen later during system startup.&lt;br/&gt;To encrypt the boot partition, go back and recreate it, selecting &lt;strong&gt;Encrypt&lt;/strong&gt; in the partition creation window.</source>
      <translation>أُنشئ قسم إقلاع منفصل مع قسم جذر مشفّر، لكن قسم الإقلاع نفسه غير مشفّر.&lt;br/&gt;&lt;br/&gt;هناك مخاوف أمنية في هذا الإعداد، لأن ملفات نظام مهمة تبقى على قسم غير مشفّر.&lt;br/&gt;يمكنك المتابعة إن أردت، لكن فتح نظام الملفات سيحدث لاحقًا أثناء إقلاع النظام.&lt;br/&gt;لتشفير قسم الإقلاع، ارجع وأنشئه من جديد مع اختيار &lt;strong&gt;تشفير&lt;/strong&gt; في نافذة إنشاء القسم.</translation>
    </message>
  </context>

  <context>
    <name>Config</name>
    <message>
      <source>&lt;h1&gt;Welcome to the Calamares installer for %1&lt;/h1&gt;</source>
      <translation>&lt;h1&gt;مرحبًا بك في برنامج كَلفارِس لتثبيت %1&lt;/h1&gt;</translation>
    </message>
    <message>
      <source>&lt;h1&gt;Welcome to the Calamares setup program for %1&lt;/h1&gt;</source>
      <translation>&lt;h1&gt;مرحبًا بك في برنامج كَلفارِس لإعداد %1&lt;/h1&gt;</translation>
    </message>
    <!-- The three job-summary lines the summary page shows above the page names. They were the visible English
         on the summary page of the 1280x800 walk (frames pre2-summary-full.png, pre2-1280x1024.png). -->
    <message>
      <source>Set timezone to %1.</source>
      <translation>تعيين المنطقة الزمنية إلى %1.</translation>
    </message>
    <!-- bookworm's 3.2.61 names both the region and the zone. -->
    <message>
      <source>Set timezone to %1/%2.</source>
      <translation>تعيين المنطقة الزمنية إلى %1/%2.</translation>
    </message>
    <!-- The two lines under the map on the location page, and again on the summary page. Upstream leaves both
         unfinished in every version, so they were the English text a person reads while choosing a country. -->
    <message>
      <source>The system language will be set to %1.</source>
      <translation>ستكون لغة النظام %1.</translation>
    </message>
    <message>
      <source>The numbers and dates locale will be set to %1.</source>
      <translation>سيكون إقليم الأرقام والتواريخ %1.</translation>
    </message>
    <message>
      <source>Keyboard model has been set to %1.</source>
      <translation>تم تعيين طراز لوحة المفاتيح إلى %1.</translation>
    </message>
    <message>
      <source>Your username must start with a lowercase letter or underscore.</source>
      <translation>يجب أن يبدأ اسم المستخدم بحرف لاتيني صغير أو بشرطة سفلية.</translation>
    </message>
    <message>
      <source>Only lowercase letters, numbers, underscore and hyphen are allowed.</source>
      <translation>لا يُسمح إلا بالحروف اللاتينية الصغيرة والأرقام والشرطة السفلية والشرطة.</translation>
    </message>
    <message>
      <source>Keyboard layout has been set to %1/%2.</source>
      <translation>تم تعيين تخطيط لوحة المفاتيح إلى %1/%2.</translation>
    </message>
  </context>

  <context>
    <name>CreatePartitionTableJob</name>
    <message>
      <source>Creating new %1 partition table on %2…</source>
      <translation>جارٍ إنشاء جدول أقسام %1 جديد على %2…</translation>
    </message>
  </context>

  <context>
    <name>SetPartFlagsJob</name>
    <message>
      <source>Set flags on %1MiB %2 partition</source>
      <translation>تعيين العلامات على قسم %2 بحجم %1 ميجابايت</translation>
    </message>
    <message>
      <source>Set flags on partition %1</source>
      <translation>تعيين العلامات على القسم %1</translation>
    </message>
    <message>
      <source>Set flags on new partition</source>
      <translation>تعيين العلامات على القسم الجديد</translation>
    </message>
    <message>
      <source>Set flags on partition &lt;strong&gt;%1&lt;/strong&gt; to &lt;strong&gt;%2&lt;/strong&gt;</source>
      <translation>تعيين علامات القسم &lt;strong&gt;%1&lt;/strong&gt; إلى &lt;strong&gt;%2&lt;/strong&gt;</translation>
    </message>
    <message>
      <source>Set flags on %1MiB &lt;strong&gt;%2&lt;/strong&gt; partition to &lt;strong&gt;%3&lt;/strong&gt;</source>
      <translation>تعيين علامات قسم &lt;strong&gt;%2&lt;/strong&gt; بحجم %1 ميجابايت إلى &lt;strong&gt;%3&lt;/strong&gt;</translation>
    </message>
    <message>
      <source>Set flags on new partition to &lt;strong&gt;%1&lt;/strong&gt;</source>
      <translation>تعيين علامات القسم الجديد إلى &lt;strong&gt;%1&lt;/strong&gt;</translation>
    </message>
  </context>

  <context>
    <name>Calamares::ViewManager</name>
    <!-- Upstream translates the main window's Install button as "&amp;ثبت", which is the imperative "record!"
         rather than the noun for installing. -->
    <message>
      <source>&amp;Install</source>
      <translation>&amp;تثبيت</translation>
    </message>
    <!-- The last page's button. Upstream leaves it empty in 3.2.61, so the button read English "&amp;Done". -->
    <message>
      <source>&amp;Done</source>
      <translation>&amp;إنهاء</translation>
    </message>
  </context>

  <context>
    <name>Calamares::ExecutionViewStep</name>
    <message>
      <source>Install</source>
      <translation>تثبيت</translation>
    </message>
  </context>

  <context>
    <name>FinishedViewStep</name>
    <!-- The step's own name in the sidebar and on the last page. Upstream says "أنهِ" (finish! as a command),
         which the sidebar draws as "أنه"; إنهاء is the plain noun. -->
    <message>
      <source>Finish</source>
      <translation>إنهاء</translation>
    </message>
  </context>

  <context>
    <name>FinishedQmlViewStep</name>
    <message>
      <source>Finish</source>
      <translation>إنهاء</translation>
    </message>
  </context>

  <context>
    <name>calamares-sidebar</name>
    <message>
      <source>About</source>
      <translation>حول</translation>
    </message>
  </context>

  <context>
    <name>PWQ</name>
    <message>
      <source>No password supplied</source>
      <translation>لم تُدخَل كلمة مرور</translation>
    </message>
  </context>
  <!-- The progress page's own status line. Upstream's catalogue carries this string but leaves it
       type="unfinished", so without an entry here it renders in English while the install runs. -->
  <context>
    <name>InitramfsJob</name>
    <message>
      <source>Creating initramfs…</source>
      <translation>جارٍ إنشاء صورة الإقلاع الأولية…</translation>
    </message>
  </context>
  <!-- The partition jobs' status lines. Upstream leaves both type="unfinished", so the progress line read
       "Creating new ... partition on /dev/vda..." in English with one Arabic word inside it, the filesystem
       name, which is translated elsewhere (frame w23.png, dbdc933). -->
  <context>
    <name>CreatePartitionJob</name>
    <message>
      <source>Creating new %1 partition on %2…</source>
      <translation>جارٍ إنشاء قسم %1 جديد على %2…</translation>
    </message>
  </context>

  <context>
    <name>CreatePartitionTableJob</name>
    <message>
      <source>Creating new %1 partition table on %2…</source>
      <translation>جارٍ إنشاء جدول أقسام %1 جديد على %2…</translation>
    </message>
  </context>

  <!-- The failure dialog's expander. Upstream leaves it type="unfinished" (ErrorDialog.ui line 40), so a
       failed install showed Arabic text above an English "Details:" toggle (frame w185full, 2026-12-17). -->
  <context>
    <name>ErrorDialog</name>
    <message>
      <source>Details:</source>
      <translation>التفاصيل:</translation>
    </message>
  </context>

  <!-- The welcome page's requirement check. Upstream leaves all four of these type="unfinished", so a machine
       that cannot take the install was refused in English (and the 2 GiB attempt got as far as unpacking before
       rsync failed, because nothing checked the disk at all). The two sentences carry the number, which is why
       the welcome page can state the minimum instead of only refusing: %1 is the requirement in GiB. -->
  <context>
    <name>GeneralRequirements</name>
    <message>
      <source>has at least %1 GiB available drive space</source>
      <translation>يملك مساحة قرص متاحة لا تقل عن %1 جيجابايت</translation>
    </message>
    <message>
      <source>There is not enough drive space. At least %1 GiB is required.</source>
      <translation>لا توجد مساحة قرص كافية. المطلوب %1 جيجابايت على الأقل.</translation>
    </message>
    <message>
      <source>has at least %1 GiB working memory</source>
      <translation>يملك ذاكرة عمل لا تقل عن %1 جيجابايت</translation>
    </message>
    <message>
      <source>The system does not have enough working memory. At least %1 GiB is required.</source>
      <translation>لا توجد ذاكرة عمل كافية في النظام. المطلوب %1 جيجابايت على الأقل.</translation>
    </message>
  </context>

  <!-- libpwquality's messages, which the Users page shows under the password field. Upstream translates all of
       them through QCoreApplication::translate("PWQ", ...) (src/modules/users/CheckPWQuality.cpp at v3.2.61) and
       every one is empty in lang/calamares_ar.ts at that tag, so a weak password would be refused with an English
       sentence in the middle of an Arabic page. Measured on the light ISO 2026-12-17: the Users page took
       sakhr1234 with all four checks green and no message at all, because the password policy is off by default.
       These entries are what a person sees once the policy is on; turning the policy on is a separate decision
       and is not made here. -->
  <context>
    <name>PWQ</name>
    <message>
      <source>Password is too short</source>
      <translation>كلمة المرور قصيرة جدًا</translation>
    </message>
    <message>
      <source>Password is too long</source>
      <translation>كلمة المرور طويلة جدًا</translation>
    </message>
    <message>
      <source>Password is too weak</source>
      <translation>كلمة المرور ضعيفة جدًا</translation>
    </message>
    <message>
      <source>Memory allocation error when setting '%1'</source>
      <translation>خطأ في تخصيص الذاكرة عند ضبط '%1'</translation>
    </message>
    <message>
      <source>Memory allocation error</source>
      <translation>خطأ في تخصيص الذاكرة</translation>
    </message>
    <message>
      <source>The password is the same as the old one</source>
      <translation>كلمة المرور مطابقة للقديمة</translation>
    </message>
    <message>
      <source>The password is a palindrome</source>
      <translation>كلمة المرور تُقرأ من الجهتين بالتساوي</translation>
    </message>
    <message>
      <source>The password differs with case changes only</source>
      <translation>كلمة المرور لا تختلف عن القديمة إلا في حالة الأحرف</translation>
    </message>
    <message>
      <source>The password is too similar to the old one</source>
      <translation>كلمة المرور شبيهة جدًا بالقديمة</translation>
    </message>
    <message>
      <source>The password contains the user name in some form</source>
      <translation>كلمة المرور تحتوي اسم المستخدم بصورة ما</translation>
    </message>
    <message>
      <source>The password contains words from the real name of the user in some form</source>
      <translation>كلمة المرور تحتوي كلمات من الاسم الحقيقي للمستخدم بصورة ما</translation>
    </message>
    <message>
      <source>The password contains forbidden words in some form</source>
      <translation>كلمة المرور تحتوي كلمات محظورة بصورة ما</translation>
    </message>
    <message>
      <source>The password contains too few digits</source>
      <translation>كلمة المرور تحتوي أرقامًا قليلة جدًا</translation>
    </message>
    <message>
      <source>The password contains too few uppercase letters</source>
      <translation>كلمة المرور تحتوي حروفًا كبيرة قليلة جدًا</translation>
    </message>
    <message>
      <source>The password contains too few lowercase letters</source>
      <translation>كلمة المرور تحتوي حروفًا صغيرة قليلة جدًا</translation>
    </message>
    <message>
      <source>The password contains too few non-alphanumeric characters</source>
      <translation>كلمة المرور تحتوي رموزًا (غير حروف وأرقام) قليلة جدًا</translation>
    </message>
    <message>
      <source>The password does not contain enough character classes</source>
      <translation>كلمة المرور لا تحتوي أصنافًا كافية من المحارف</translation>
    </message>
    <message>
      <source>The password contains too many same characters consecutively</source>
      <translation>كلمة المرور تحتوي محارف متطابقة متتالية أكثر من اللازم</translation>
    </message>
    <message>
      <source>The password contains too many characters of the same class consecutively</source>
      <translation>كلمة المرور تحتوي محارف متتالية من الصنف نفسه أكثر من اللازم</translation>
    </message>
    <message>
      <source>The password is a rotated version of the previous one</source>
      <translation>كلمة المرور نسخة مُدارة من السابقة</translation>
    </message>
    <message>
      <source>The password contains too long of a monotonic character sequence</source>
      <translation>كلمة المرور تحتوي تسلسلًا رتيبًا طويلًا جدًا من المحارف</translation>
    </message>
    <message>
      <source>No password supplied</source>
      <translation>لم تُدخَل كلمة مرور</translation>
    </message>
    <message>
      <source>Password is empty</source>
      <translation>كلمة المرور فارغة</translation>
    </message>
    <message>
      <source>Cannot obtain random numbers from the RNG device</source>
      <translation>تعذّر الحصول على أرقام عشوائية من جهاز توليد الأرقام</translation>
    </message>
    <message>
      <source>Password generation failed - required entropy too low for settings</source>
      <translation>فشل توليد كلمة المرور: العشوائية المطلوبة أقل من اللازم لهذه الإعدادات</translation>
    </message>
    <message>
      <source>The password fails the dictionary check - %1</source>
      <translation>كلمة المرور لم تجتز فحص القاموس: %1</translation>
    </message>
    <message>
      <source>The password fails the dictionary check</source>
      <translation>كلمة المرور لم تجتز فحص القاموس</translation>
    </message>
    <message>
      <source>Unknown setting - %1</source>
      <translation>إعداد غير معروف: %1</translation>
    </message>
    <message>
      <source>Unknown setting</source>
      <translation>إعداد غير معروف</translation>
    </message>
    <message>
      <source>Bad integer value of setting - %1</source>
      <translation>قيمة عددية غير صالحة للإعداد: %1</translation>
    </message>
    <message>
      <source>Bad integer value</source>
      <translation>قيمة عددية غير صالحة</translation>
    </message>
    <message>
      <source>Setting %1 is not of integer type</source>
      <translation>الإعداد %1 ليس من النوع العددي</translation>
    </message>
    <message>
      <source>Setting is not of integer type</source>
      <translation>الإعداد ليس من النوع العددي</translation>
    </message>
    <message>
      <source>Setting %1 is not of string type</source>
      <translation>الإعداد %1 ليس من نوع النص</translation>
    </message>
    <message>
      <source>Setting is not of string type</source>
      <translation>الإعداد ليس من نوع النص</translation>
    </message>
    <message>
      <source>Opening the configuration file failed</source>
      <translation>تعذّر فتح ملف الإعداد</translation>
    </message>
    <message>
      <source>The configuration file is malformed</source>
      <translation>ملف الإعداد تالف البنية</translation>
    </message>
    <message>
      <source>Fatal failure</source>
      <translation>فشل جسيم</translation>
    </message>
    <message>
      <source>Unknown error</source>
      <translation>خطأ غير معروف</translation>
    </message>
  </context>
</TS>
