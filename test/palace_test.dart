import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studio_core/app/game_api.dart';
import 'package:studio_core/core/game_rules.dart';
import 'package:studio_core/core/level_plan.dart';
import 'package:studio_core/core/rng.dart';
import 'package:zihin_motoru/src/catalog.dart';
import 'package:zihin_motoru/src/core.dart';
import 'package:zihin_motoru/src/kinds/palace.dart';
import 'package:zihin_motoru/src/kinds/palace_texts.dart';

PlayContext _ctx(GeneratedLevel gl, String lang, List<RoundResult> out) => PlayContext(
      spec: gl.spec,
      generated: gl,
      resume: const {},
      pieceColors: const [Color(0xFF3E6FB0), Color(0xFFC8553D)],
      background: const [Color(0xFF203040), Color(0xFF304050)],
      colorBlind: false,
      reducedMotion: false,
      leftHanded: false,
      lang: lang,
      t: (k, [p = const {}]) => k,
      finish: out.add,
      saveResume: (_) {},
      requestHint: () async => true,
      requestBooster: () async => true,
      requestContinue: () async => false,
      sfx: (_) {},
    );

void main() {
  test('metinler 33 dilde, yer tutucular tam', () {
    for (final e in kPalaceTexts.entries) {
      expect(e.value.length, 33, reason: e.key);
      if (e.key == 'pz_score') expect(e.value.every((s) => s.contains('{n}') && s.contains('{m}')), isTrue);
    }
  });

  test('zorluk eğrisi: durak sayısı ve sıra biçimi artar, seçenekler doğru eşyayı içerir', () {
    const k = PalaceKind();
    var prev = 0;
    for (var d = 1; d <= 10; d++) {
      final p = k.make(d, SeededRandom(d * 31)) as PalacePuzzle;
      expect(k.check(p), isTrue);
      expect(p.n, greaterThanOrEqualTo(prev));
      prev = p.n;
      if (d <= 3) expect(p.mode, 0);
    }
    final rules = brainRulesFor('oyun-hafiza-sarayi', 'hafiza-sarayi');
    final planner = LevelPlanner(gameId: rules.gameId, optionalMechanics: const []);
    for (final n in const [1, 2, 3, 5, 10, 500, 50000]) {
      expect(rules.build(planner.spec(n)).validation.ok, isTrue, reason: '$n');
    }
    expect(palaceLayout(9, 0.5).length, 9);
  });

  for (final lang in const ['tr', 'ar', 'ja']) {
    for (final size in const [Size(393, 852), Size(1280, 800)]) {
      testWidgets('oyun ($lang ${size.width.toInt()}): çalış, yürü, doğru yanıtlarla kazan', (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final rules = brainRulesFor('oyun-hafiza-sarayi', 'hafiza-sarayi');
        final gl = rules.build(LevelPlanner(gameId: rules.gameId, optionalMechanics: const []).spec(5));
        final p = (gl.puzzle as BLevel).puzzle as PalacePuzzle;
        final out = <RoundResult>[];
        await tester.pumpWidget(MaterialApp(
          home: Directionality(
            textDirection: lang == 'ar' ? TextDirection.rtl : TextDirection.ltr,
            child: Scaffold(body: BrainStage(ctx: _ctx(gl, lang, out), rules: rules)),
          ),
        ));
        await tester.pump();
        await tester.tap(find.byIcon(Icons.directions_walk));
        await tester.pump();
        // Çalışma: kendiliğinden ilerler; birkaçını düğmeyle geç.
        await tester.tap(find.byIcon(Icons.skip_next));
        await tester.pump();
        for (var k = 0; k < p.n; k++) {
          await tester.pump(Duration(milliseconds: p.studyMs + 50));
        }
        expect(tester.takeException(), isNull);
        // Hatırlama.
        for (var q = 0; q < p.n; q++) {
          final right = p.items[p.order[q]];
          await tester.tap(find.byKey(ValueKey('opt$right')));
          await tester.pump(const Duration(milliseconds: 500));
        }
        await tester.pump(const Duration(seconds: 2));
        expect(tester.takeException(), isNull);
        expect(out.single.won, isTrue);
        expect(out.single.stars, 3);
      });
    }
  }

  testWidgets('yanlış yanıtlarla kaybedilir', (tester) async {
    final rules = brainRulesFor('oyun-hafiza-sarayi', 'hafiza-sarayi');
    final gl = rules.build(LevelPlanner(gameId: rules.gameId, optionalMechanics: const []).spec(3));
    final p = (gl.puzzle as BLevel).puzzle as PalacePuzzle;
    final out = <RoundResult>[];
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: BrainStage(ctx: _ctx(gl, 'tr', out), rules: rules))));
    await tester.tap(find.byIcon(Icons.directions_walk));
    await tester.pump();
    for (var k = 0; k < p.n; k++) {
      await tester.pump(Duration(milliseconds: p.studyMs + 50));
    }
    for (var q = 0; q < p.n; q++) {
      final right = p.items[p.order[q]];
      final wrong = p.options[q].firstWhere((o) => o != right);
      await tester.tap(find.byKey(ValueKey('opt$wrong')));
      await tester.pump(const Duration(milliseconds: 1200));
    }
    await tester.pump(const Duration(seconds: 2));
    expect(out.single.won, isFalse);
  });
}
