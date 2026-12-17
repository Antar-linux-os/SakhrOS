<?xml version="1.0" encoding="utf-8"?>
<!DOCTYPE TS>
<!--
  ar-append.ts - Arabic for strings the running Calamares asks for but its shipped .ts does not contain.

  These are not overlay entries that failed to place: the msgid is absent from upstream's
  lang/calamares_ar.ts at the tag we build against, while the source at that same tag still passes the
  literal through QCoreApplication::translate(). Measured on the live light ISO 2026-12-17: the summary
  page drew "Erase disk /dev/vda (vda) and install 0.1 صخر." in English beside Arabic headings, and
  grep -c 'and install' on lang/calamares_ar.ts at v3.2.61 is 0, while
  src/modules/partition/PartitionViewStep.cpp:150 and :189 at v3.2.61 do translate those two strings
  with context "PartitionViewStep". Upstream's .ts lags its source, so the entry cannot be placed into
  it and has to be added instead.

  merge-ar.py adds each entry only when the merged file does not already carry it, so this file is safe
  for the home edition too, where the same strings are present and the overlay already covers them.
  Every entry needs its C++ file and line in the comment above it, so the claim can be re-checked.

  The third entry is different in kind: upstream never translates it at all, so patching the source is
  what makes the lookup happen (patches/0004-toggle-log-from-the-catalogue.patch wraps the literal in
  QCoreApplication::translate with this context). The catalogue entry and the patch have to ship
  together; either one alone changes nothing on screen.
-->
<TS version="2.1" language="ar">
  <context>
    <name>PartitionViewStep</name>
    <!-- src/modules/partition/PartitionViewStep.cpp:150 (v3.2.61) -->
    <message>
      <source>&lt;strong&gt;Erase&lt;/strong&gt; disk and install %1.</source>
      <translation>&lt;strong&gt;مسح&lt;/strong&gt; القرص وتثبيت %1.</translation>
    </message>
    <!-- src/modules/partition/PartitionViewStep.cpp:189 (v3.2.61) -->
    <message>
      <source>&lt;strong&gt;Erase&lt;/strong&gt; disk &lt;strong&gt;%2&lt;/strong&gt; (%3) and install %1.</source>
      <translation>&lt;strong&gt;مسح&lt;/strong&gt; القرص &lt;strong&gt;%2&lt;/strong&gt; (%3) وتثبيت %1.</translation>
    </message>
  </context>
  <context>
    <name>ExecutionViewStep</name>
    <!-- src/libcalamaresui/viewpages/ExecutionViewStep.cpp:97-104 (v3.2.61), after patches/0008 -->
    <message>
      <source>Toggle log</source>
      <translation>إظهار السجل</translation>
    </message>
  </context>
  <context>
    <name>Config</name>
    <!-- src/modules/keyboard/Config.cpp:prettyStatus (v3.2.61), after patches/0009 -->
    <message>
      <source>Set keyboard layout to %1.</source>
      <translation>اضبط تخطيط لوحة المفاتيح على %1.</translation>
    </message>
  </context>
</TS>
