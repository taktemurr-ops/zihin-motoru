import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:studio_core/app/services/audio.dart';
import 'package:studio_core/core/rng.dart';
import 'package:studio_core/core/strings.dart';

import '../core.dart';
import '../studio_chrome.dart';
import 'palace_texts.dart';

// ---------------------------------------------------------------- Hafıza Sarayı

/// Saray durakları (mobilya/yer simgeleri) ve bırakılacak eşyalar.
const kPalaceSpots = <IconData>[
  Icons.door_front_door, Icons.stairs, Icons.bed, Icons.weekend, Icons.kitchen, Icons.bathtub, Icons.window,
  Icons.menu_book, Icons.fireplace, Icons.piano, Icons.fence, Icons.water_drop, Icons.chair, Icons.light, Icons.tv,
  Icons.local_florist, Icons.desk, Icons.shower,
];

const kPalaceItems = <IconData>[
  Icons.key, Icons.beach_access, Icons.pets, Icons.music_note, Icons.lightbulb, Icons.watch, Icons.anchor, Icons.cake,
  Icons.sailing, Icons.flight, Icons.directions_bike, Icons.local_cafe, Icons.star, Icons.favorite, Icons.diamond,
  Icons.eco, Icons.icecream, Icons.sports_soccer, Icons.camera_alt, Icons.headphones, Icons.palette, Icons.rocket_launch,
  Icons.local_pizza, Icons.umbrella, Icons.emoji_nature, Icons.bug_report, Icons.cruelty_free, Icons.spa, Icons.wb_sunny,
  Icons.nightlight, Icons.toys, Icons.sports_basketball,
];

/// Açık durak zemininde okunur (kontrast ≥ 3) koyu tonlar.
const kPalaceItemColors = <Color>[
  Color(0xFFB5523A), Color(0xFF2F6AA3), Color(0xFF3F7F5F), Color(0xFF8C5E12), Color(0xFF7A4F8C), Color(0xFF22708F),
  Color(0xFFA8432A), Color(0xFF1F6B62),
];

String pz(String lang, String key, [Map<String, Object> a = const {}]) {
  var s = Strings.pick(kPalaceTexts[key]!, lang);
  a.forEach((k, v) => s = s.replaceAll('{$k}', '$v'));
  return s;
}

/// Bir tur: [spots] durak simgeleri (yol sırasıyla), [items] her durağa
/// bırakılan eşya; [order] hatırlama sorularının durak sırası; [options]
/// her soru için seçenekler (doğru eşya dahil).
class PalacePuzzle extends BPuzzle {
  final int palace;
  final List<int> spots;
  final List<int> items;
  final List<int> order;
  final List<List<int>> options;
  final int studyMs;

  /// 0 baştan sona, 1 sondan başa, 2 karışık.
  final int mode;
  const PalacePuzzle(this.palace, this.spots, this.items, this.order, this.options, this.studyMs, this.mode);

  int get n => spots.length;
}

class PalaceKind extends BrainKind {
  @override
  String get id => 'hafiza-sarayi';
  const PalaceKind();

  @override
  BPuzzle? make(int d, SeededRandom r) {
    final n = math.min(4 + d, 14); // 5..14 durak
    final spots = List<int>.generate(kPalaceSpots.length, (i) => i);
    r.shuffle(spots);
    final items = List<int>.generate(kPalaceItems.length, (i) => i);
    r.shuffle(items);
    final chosen = items.sublist(0, n);
    final spare = items.sublist(n);
    final mode = d <= 3 ? 0 : (d <= 6 ? (r.nextInt(2) == 0 ? 0 : 1) : (r.nextInt(3) == 0 ? 1 : 2));
    final order = List<int>.generate(n, (i) => i);
    if (mode == 1) {
      order.setAll(0, order.reversed.toList());
    } else if (mode == 2) {
      r.shuffle(order);
    }
    final k = math.min(4 + d ~/ 3, 6); // seçenek sayısı
    final options = <List<int>>[];
    for (final s in order) {
      final right = chosen[s];
      // Çeldiriciler: önce saraydaki diğer eşyalar (yakın duraklar), sonra yabancı eşyalar.
      final near = [for (var j = 0; j < n; j++) if (j != s && (j - s).abs() <= 2) chosen[j]];
      r.shuffle(near);
      final pool = [...near.take(d >= 5 ? 2 : 1), ...spare];
      final opts = <int>[right];
      for (final x in pool) {
        if (opts.length >= k) break;
        if (!opts.contains(x)) opts.add(x);
      }
      r.shuffle(opts);
      options.add(opts);
    }
    return PalacePuzzle(r.nextInt(3), spots.sublist(0, n), chosen, order, options, math.max(1400, 3600 - d * 220), mode);
  }

  @override
  bool check(BPuzzle p) {
    if (p is! PalacePuzzle) return false;
    if (p.items.toSet().length != p.n || p.spots.toSet().length != p.n) return false;
    if (p.order.toSet().length != p.n || p.options.length != p.n) return false;
    for (var q = 0; q < p.n; q++) {
      final o = p.options[q];
      if (!o.contains(p.items[p.order[q]]) || o.toSet().length != o.length || o.length < 3) return false;
    }
    return true;
  }

  @override
  Widget build(BrainPlay play) => _PalaceView(play: play);
}

/// Durakların ekrandaki konumu: yılan biçimli yol (0..1 birimlerinde).
List<Offset> palaceLayout(int n, double aspect) {
  final cols = aspect > 1.2 ? 5 : 3;
  final rows = (n / cols).ceil();
  return [
    for (var i = 0; i < n; i++)
      () {
        final r = i ~/ cols;
        var c = i % cols;
        if (r.isOdd) c = cols - 1 - c;
        return Offset((c + 0.5) / cols, (r + 0.5) / math.max(rows, 1));
      }()
  ];
}

class _PalaceView extends StatefulWidget {
  final BrainPlay play;
  const _PalaceView({required this.play});

  @override
  State<_PalaceView> createState() => _PalaceViewState();
}

class _PalaceViewState extends State<_PalaceView> with Ticker {
  late final PalacePuzzle p = widget.play.puzzle as PalacePuzzle;

  /// intro, study, recall, done
  String phase = 'intro';
  int at = 0; // çalışmada durak, hatırlamada soru
  final Map<int, bool> answers = {}; // durak -> doğru mu
  int? picked;
  int correct = 0;

  String get lang => widget.play.lang;

  static const _walls = [
    [Color(0xFF3B2F4A), Color(0xFF5A4A6E), Color(0xFFE9DDC6)],
    [Color(0xFF2E3B4A), Color(0xFF4A6278), Color(0xFFDCE6EC)],
    [Color(0xFF2F4A35), Color(0xFF4E7A55), Color(0xFFE5EED8)],
  ];

  void _studyNext() {
    if (phase != 'study') return;
    widget.play.ctx.sfx(Sfx.tap);
    if (at + 1 >= p.n) {
      setState(() {
        phase = 'recall';
        at = 0;
      });
      return;
    }
    setState(() => at++);
    _autoAdvance();
  }

  void _autoAdvance() {
    final mine = at;
    later(p.studyMs, () {
      if (phase == 'study' && at == mine) _studyNext();
    });
  }

  void _start() {
    setState(() {
      phase = 'study';
      at = 0;
    });
    startClock();
    _autoAdvance();
  }

  void _answer(int item) {
    if (phase != 'recall' || picked != null) return;
    final spot = p.order[at];
    final ok = p.items[spot] == item;
    widget.play.ctx.sfx(ok ? Sfx.place : Sfx.error);
    setState(() {
      picked = item;
      answers[spot] = ok;
      if (ok) correct++;
    });
    later(ok ? 450 : 1100, () {
      setState(() {
        picked = null;
        if (at + 1 < p.n) {
          at++;
        } else {
          phase = 'done';
          ended = true;
        }
      });
      if (phase == 'done') _finish();
    });
  }

  void _finish() {
    final need = (p.n * (widget.play.d >= 7 ? 0.8 : 0.7)).ceil();
    final acc = correct / p.n;
    final head = pz(lang, 'pz_score', {'n': correct, 'm': p.n});
    if (correct >= need) {
      widget.play.ctx.sfx(Sfx.clear);
      later(700, () => widget.play.win(score: correct * 100 + math.max(0, 300 - seconds), stars: starsBy(acc), seconds: seconds, correct: correct));
    } else {
      later(900, () => widget.play.lose(seconds: seconds, correct: correct, headline: head));
    }
  }

  @override
  Widget build(BuildContext context) {
    final walls = _walls[p.palace % 3];
    final studySpot = phase == 'study' ? at : -1;
    final askSpot = phase == 'recall' ? p.order[at] : -1;
    final status = switch (phase) {
      'study' => '${at + 1} / ${p.n}',
      'recall' || 'done' => pz(lang, 'pz_score', {'n': correct, 'm': p.n}),
      _ => '',
    };
    final hint = switch (p.mode) { 1 => pz(lang, 'pz_reverse'), 2 => pz(lang, 'pz_random'), _ => '' };
    return Column(children: [
      BrainBar(lang: lang, left: clock(), status: status),
      Expanded(
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: LayoutBuilder(builder: (context, box) {
            final pos = palaceLayout(p.n, box.maxWidth / math.max(1, box.maxHeight));
            final cell = math.min(box.maxWidth / (box.maxWidth > box.maxHeight * 1.2 ? 5 : 3), box.maxHeight / ((p.n / (box.maxWidth > box.maxHeight * 1.2 ? 5 : 3)).ceil()));
            final r = math.min(44.0, cell * 0.3);
            return Stack(children: [
              Positioned.fill(child: CustomPaint(painter: _PalacePainter(pos, walls, studySpot >= 0 ? studySpot : askSpot, phase == 'study' ? at : p.n))),
              for (var i = 0; i < p.n; i++)
                Positioned(
                  left: pos[i].dx * box.maxWidth - r,
                  top: pos[i].dy * box.maxHeight - r,
                  width: r * 2,
                  height: r * 2,
                  child: _Spot(
                    spot: kPalaceSpots[p.spots[i]],
                    number: i + 1,
                    item: (i == studySpot || (phase != 'study' && phase != 'intro' && answers[i] == true) || phase == 'done')
                        ? p.items[i]
                        : null,
                    wrong: answers[i] == false,
                    active: i == studySpot || i == askSpot,
                    size: r * 2,
                    wall: walls[2],
                  ),
                ),
            ]);
          }),
        ),
      ),
      _panel(hint),
    ]);
  }

  Widget _itemIcon(int item, double size) => Icon(kPalaceItems[item], size: size, color: kPalaceItemColors[item % kPalaceItemColors.length]);

  Widget _panel(String hint) {
    const txt = TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: Colors.white);
    final Widget body;
    switch (phase) {
      case 'intro':
        body = Column(mainAxisSize: MainAxisSize.min, children: [
          Text(pz(lang, 'pz_intro'), textAlign: TextAlign.center, style: txt),
          if (hint.isNotEmpty) Text(hint, textAlign: TextAlign.center, style: const TextStyle(color: kStudioSubtle)),
          const SizedBox(height: 10),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFF2C94C),
              foregroundColor: const Color(0xFF22303F),
              minimumSize: const Size(200, 52),
              textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            onPressed: _start,
            icon: const Icon(Icons.directions_walk),
            label: Text(pz(lang, 'pz_start')),
          ),
        ]);
      case 'study':
        body = Row(children: [
          Container(
            width: 76,
            height: 76,
            decoration: BoxDecoration(color: const Color(0xFFF4F1EA), borderRadius: BorderRadius.circular(18)),
            child: Center(child: _itemIcon(p.items[at], 52)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              Text(pz(lang, 'pz_imagine'), style: txt),
              const SizedBox(height: 6),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: FilledButton.icon(onPressed: _studyNext, icon: const Icon(Icons.skip_next), label: Text(pz(lang, 'pz_next'))),
              ),
            ]),
          ),
        ]);
      case 'recall':
        final spot = p.order[at];
        final opts = p.options[at];
        body = Column(mainAxisSize: MainAxisSize.min, children: [
          Text('${pz(lang, 'pz_walk')} (${spot + 1})', textAlign: TextAlign.center, style: txt),
          const SizedBox(height: 8),
          Wrap(spacing: 10, runSpacing: 10, alignment: WrapAlignment.center, children: [
            for (final o in opts)
              GestureDetector(
                key: ValueKey('opt$o'),
                onTap: () => _answer(o),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: picked == null
                        ? const Color(0xFFF4F1EA)
                        : (o == p.items[spot] ? const Color(0xFFB9E4C9) : (o == picked ? const Color(0xFFF3B7A8) : const Color(0xFFF4F1EA))),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Center(child: _itemIcon(o, 40)),
                ),
              ),
          ]),
        ]);
      default:
        body = Text(pz(lang, 'pz_score', {'n': correct, 'm': p.n}), textAlign: TextAlign.center, style: txt);
    }
    return SafeArea(
      top: false,
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.fromLTRB(10, 0, 10, 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.3), borderRadius: BorderRadius.circular(18)),
        child: body,
      ),
    );
  }
}

class _Spot extends StatelessWidget {
  final IconData spot;
  final int number;
  final int? item;
  final bool wrong;
  final bool active;
  final double size;
  final Color wall;
  const _Spot({required this.spot, required this.number, required this.item, required this.wrong, required this.active, required this.size, required this.wall});

  @override
  Widget build(BuildContext context) {
    final it = item;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      decoration: BoxDecoration(
        color: wall,
        shape: BoxShape.circle,
        border: Border.all(color: active ? const Color(0xFFF2C94C) : (wrong ? const Color(0xFFE53935) : const Color(0xFF8C7B66)), width: active ? 4 : 2),
        boxShadow: [if (active) const BoxShadow(color: Color(0x88F2C94C), blurRadius: 16)],
      ),
      child: Stack(alignment: Alignment.center, children: [
        Icon(spot, size: size * 0.42, color: const Color(0xFF6B5A48).withValues(alpha: it == null ? 1 : 0.25)),
        if (it != null)
          TweenAnimationBuilder<double>(
            key: ValueKey('i$number-$it'),
            tween: Tween(begin: 0.3, end: 1),
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOutBack,
            builder: (_, v, __) => Transform.scale(
              scale: v,
              child: Icon(kPalaceItems[it], size: size * 0.5, color: kPalaceItemColors[it % kPalaceItemColors.length]),
            ),
          ),
        Positioned(
          right: 0,
          top: 0,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
            decoration: BoxDecoration(color: const Color(0xFF22303F), borderRadius: BorderRadius.circular(8)),
            child: Text('$number', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: Colors.white)),
          ),
        ),
      ]),
    );
  }
}

/// Saray zemini: odaları andıran karolar ve duraklar arası yol.
class _PalacePainter extends CustomPainter {
  final List<Offset> pos;
  final List<Color> walls;
  final int focus;
  final int walked;
  _PalacePainter(this.pos, this.walls, this.focus, this.walked);

  @override
  void paint(Canvas c, Size s) {
    final r = RRect.fromRectAndRadius(Offset.zero & s, const Radius.circular(22));
    c.drawRRect(r, Paint()..color = walls[0]);
    // Karo deseni (oda zemini).
    final tile = Paint()..color = walls[1].withValues(alpha: 0.35);
    const k = 28.0;
    for (var y = 0.0; y < s.height; y += k) {
      for (var x = ((y / k).floor().isEven ? 0.0 : k); x < s.width; x += k * 2) {
        c.drawRect(Rect.fromLTWH(x, y, k, k), tile);
      }
    }
    // Sütunlar (kenarlarda).
    final col = Paint()..color = walls[2].withValues(alpha: 0.18);
    for (final x in [8.0, s.width - 20]) {
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, 12, 12, s.height - 24), const Radius.circular(6)), col);
    }
    // Yol.
    final pts = [for (final p in pos) Offset(p.dx * s.width, p.dy * s.height)];
    for (var i = 0; i + 1 < pts.length; i++) {
      final done = i < walked;
      c.drawLine(pts[i], pts[i + 1], Paint()
        ..color = done ? const Color(0xCCF2C94C) : const Color(0x55FFFFFF)
        ..strokeWidth = done ? 5 : 3
        ..strokeCap = StrokeCap.round);
    }
    if (focus >= 0 && focus < pts.length) {
      c.drawCircle(pts[focus], 60, Paint()..color = const Color(0x22F2C94C));
    }
  }

  @override
  bool shouldRepaint(covariant _PalacePainter o) => true;
}
