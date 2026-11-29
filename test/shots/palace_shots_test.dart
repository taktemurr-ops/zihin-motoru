// Hafıza Sarayı ekran görüntüleri (yalnız SHOTS=true ile; CI'da elle çalıştırma).
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studio_core/app/game_api.dart';
import 'package:studio_core/app/studio_ui.dart';
import 'package:studio_core/core/game_rules.dart';
import 'package:studio_core/core/level_plan.dart';
import 'package:zihin_motoru/src/catalog.dart';
import 'package:zihin_motoru/src/core.dart';
import 'package:zihin_motoru/src/kinds/palace.dart';

const _on = bool.fromEnvironment('SHOTS');

Future<void> _fonts() async {
  final root = Platform.environment['FLUTTER_ROOT'] ?? '';
  final dir = Directory('$root/bin/cache/artifacts/material_fonts');
  if (!dir.existsSync()) return;
  final files = dir.listSync().whereType<File>().toList();
  final roboto = FontLoader('Roboto');
  for (final f in files.where((f) => f.path.contains('Roboto') && f.path.endsWith('.ttf'))) {
    roboto.addFont(Future.value(f.readAsBytesSync().buffer.asByteData()));
  }
  await roboto.load();
  // Tuvale yazılan metinler (TextPainter, aile belirtilmemiş) test motorunun
  // varsayılan ailesini kullanır: onu da gerçek yazı tipiyle doldur.
  for (final fam in const ['FlutterTest', 'Ahem']) {
    final l = FontLoader(fam);
    for (final f in files.where((f) => f.path.contains('Roboto-Regular') || f.path.contains('Roboto-Bold'))) {
      l.addFont(Future.value(f.readAsBytesSync().buffer.asByteData()));
    }
    await l.load();
  }
  // Arapça (RTL) ve CJK görüntüleri için sistem Noto yazı tipleri (CI'da kurulur).
  const extra = {
    'NotoArabic': '/usr/share/fonts/truetype/noto/NotoSansArabic-Regular.ttf',
    'NotoCJK': '/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc',
  };
  for (final e in extra.entries) {
    final f = File(e.value);
    if (!f.existsSync()) continue;
    for (final fam in [e.key, 'FlutterTest', 'Roboto']) {
      final l = FontLoader(fam)..addFont(Future.value(f.readAsBytesSync().buffer.asByteData()));
      await l.load();
    }
  }
  final icons = FontLoader('MaterialIcons');
  for (final f in files.where((f) => f.path.contains('MaterialIcons'))) {
    icons.addFont(Future.value(f.readAsBytesSync().buffer.asByteData()));
  }
  await icons.load();
}


PlayContext _ctx(GeneratedLevel gl, String lang) => PlayContext(
      spec: gl.spec,
      generated: gl,
      resume: const {},
      pieceColors: const [Color(0xFF3E6FB0), Color(0xFFC8553D)],
      background: const [Color(0xFF1A2E5C), Color(0xFF3A6FC4)],
      colorBlind: false,
      reducedMotion: false,
      leftHanded: false,
      lang: lang,
      t: (k, [p = const {}]) => k,
      finish: (_) {},
      saveResume: (_) {},
      requestHint: () async => true,
      requestBooster: () async => true,
      requestContinue: () async => false,
      sfx: (_) {},
    );

final _key = GlobalKey();

Widget _host(Widget child, String lang) => RepaintBoundary(
      key: _key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
            colorSchemeSeed: const Color(0xFF4B3F72),
            fontFamily: 'Roboto',
            fontFamilyFallback: const ['NotoArabic', 'NotoCJK'],
            extensions: [StudioLook.fromSeed(const Color(0xFF4B3F72))]),
        home: Scaffold(
          body: SafeArea(child: Directionality(textDirection: lang == 'ar' ? TextDirection.rtl : TextDirection.ltr, child: child)),
        ),
      ),
    );

Future<void> _snap(WidgetTester t, String name) async {
  await t.runAsync(() async {
    final b = _key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: 1);
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    final f = File('build/shots/$name.png')..createSync(recursive: true);
    f.writeAsBytesSync(data!.buffer.asUint8List());
  });
}

void main() {
  if (!_on) return;
  for (final lang in const ['tr', 'ar', 'ja']) {
    testWidgets('shots palace $lang', (t) async {
      await _fonts();
      final sizes = lang == 'tr' ? const [('p', Size(393, 852)), ('t', Size(1280, 800))] : const [('p', Size(393, 852))];
      final levels = lang == 'tr' ? const [1, 5, 10] : const [5];
      for (final dev in sizes) {
        t.view.physicalSize = dev.$2;
        t.view.devicePixelRatio = 1;
        for (final lv in dev.$1 == 't' ? const [10] : levels) {
          final rules = brainRulesFor('oyun-hafiza-sarayi', 'hafiza-sarayi');
          final gl = rules.build(LevelPlanner(gameId: rules.gameId, optionalMechanics: const []).spec(lv));
          final p = gl.puzzle.puzzle as PalacePuzzle;
          await t.pumpWidget(_host(BrainStage(ctx: _ctx(gl, lang), rules: rules), lang));
          await t.pump(const Duration(milliseconds: 300));
          final tag = 'hafiza-sarayi_${lang}_L${lv}_${dev.$1}';
          await _snap(t, '${tag}_0giris');
          await t.tap(find.byIcon(Icons.directions_walk));
          await t.pump(const Duration(milliseconds: 400));
          await t.tap(find.byIcon(Icons.skip_next));
          await t.pump(const Duration(milliseconds: 400));
          await _snap(t, '${tag}_1calisma');
          for (var k = 0; k < p.n; k++) {
            await t.pump(Duration(milliseconds: p.studyMs + 50));
          }
          await t.pump(const Duration(milliseconds: 300));
          await _snap(t, '${tag}_2hatirla');
          for (var q = 0; q < p.n; q++) {
            final right = p.items[p.order[q]];
            final pick = q == 1 ? p.options[q].firstWhere((o) => o != right) : right;
            await t.tap(find.byKey(ValueKey('opt$pick')));
            await t.pump(const Duration(milliseconds: 200));
            if (q == 1) await _snap(t, '${tag}_3yanlis');
            await t.pump(const Duration(milliseconds: 1000));
          }
          await t.pump(const Duration(milliseconds: 300));
          await _snap(t, '${tag}_4son');
          await t.pumpWidget(const SizedBox());
          await t.pump(const Duration(seconds: 2));
        }
      }
      t.view.reset();
    }, timeout: const Timeout(Duration(minutes: 5)));
  }
}
