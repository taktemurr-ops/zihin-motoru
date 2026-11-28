import 'package:flutter_test/flutter_test.dart';
import 'package:studio_core/core/rng.dart';
import 'package:zihin_motoru/src/kinds/memory.dart';
import 'package:zihin_motoru/src/kinds/speed.dart' show kFalseStartMs;

/// QA (28.11): beyin egzersizi puanlaması oynamadan ya da rastgele basarak
/// kazanılamaz.
void main() {
  test('N-Geri: hiç basmamak ya da her şeye basmak kazandırmaz, kusursuz oyun kazandırır', () {
    for (var d = 1; d <= 10; d++) {
      for (var s = 0; s < 50; s++) {
        final p = const NBackKind().make(d, SeededRandom(s * 13 + d)) as NBackPuzzle;
        var m = 0;
        for (var i = 0; i < p.stream.length; i++) {
          if (p.isMatch(i)) m++;
        }
        final non = p.stream.length - m;
        // Hiç basmamak.
        expect(nBackAccuracy(p, 0, 0), lessThan(0.75), reason: 'd$d s$s');
        // Her şeye basmak.
        expect(nBackAccuracy(p, m, non), lessThan(0.75), reason: 'd$d s$s');
        // Kusursuz.
        expect(nBackAccuracy(p, m, 0), 1.0);
      }
    }
  });

  test('Tepki: yanlış başlangıç eşiği insan tepki süresinin altında', () {
    expect(kFalseStartMs, inInclusiveRange(80, 150));
  });
}
