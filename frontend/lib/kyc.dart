import 'dart:async';

import 'package:bank_core/bank_core.dart';
import 'package:camera/camera.dart' show ResolutionPreset;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'camera.dart';
import 'parts.dart';

class ConsentScreen extends StatefulWidget {
  const ConsentScreen({super.key});

  @override
  State<ConsentScreen> createState() => _ConsentScreenState();
}

class _ConsentScreenState extends State<ConsentScreen> {
  /// The version and language that the box was ticked for. Another text has to be ticked again.
  String _agreed = '';

  @override
  Widget build(BuildContext context) {
    final f = context.f, back = f.canGoBack, t = f.terms, id = '${t?.version} ${t?.lang}';
    final agreed = t != null && _agreed == id;
    return Frame(
      title: context.t('consent_t'),
      head: back ? null : const BrandBar(),
      body: f.canResume
          ? Column(
              children: [
                const Mark(Icons.badge_outlined),
                Txt.title(context.t('k_inProgress'), align: TextAlign.center),
                gap8,
                Txt.mute(context.t('k_inProgress_b'), align: TextAlign.center),
                gap14,
                const MsgBox(),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (!back) ...[Txt.title(context.t('gate_t')), gap8, Txt.mute(context.t('gate_b')), gap14],
                const MsgBox(),
                // First, so that it is in view next to the box to tick, also on a small phone.
                if (t == null || t.due) ...[_TermsCard(t, f.termsLoading), gap14],
                const Tips(),
              ],
            ),
      foot: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (f.canResume)
            Btn(context.t('k_inProgress_a'), context.act.openKyc)
          else ...[
            if (t != null && t.due) ...[
              Box(
                child: CheckboxListTile(
                  value: agreed,
                  onChanged: (v) => setState(() => _agreed = v ?? false ? id : ''),
                  activeColor: C.orange,
                  controlAffinity: ListTileControlAffinity.leading,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                  title: Txt(context.t('consent_ok'), size: 14),
                ),
              ),
              const SizedBox(height: 10),
            ],
            Btn(context.t('continue'), () => context.act.beginKyc(agreed: agreed), on: t != null && (agreed || !t.due)),
          ],
          if (!back) Btn(context.t('logout'), context.act.logout, plain: true),
        ],
      ),
    );
  }
}

/// What the person agrees to, word for word as the bank's server sends it.
class _TermsCard extends StatelessWidget {
  const _TermsCard(this.terms, this.loading);
  final Terms? terms;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final t = terms;
    return Box(
      pad: const EdgeInsets.fromLTRB(18, 16, 18, 10),
      child: SizedBox(
        width: double.infinity,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (t != null) ...[
              Txt.bold(t.title, size: 17),
              gap8,
              for (final (item, line) in t.lines)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: item
                      ? Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(
                              width: 18,
                              child: Txt('•', w: FontWeight.w800, color: C.vivid),
                            ),
                            Expanded(child: Txt(line)),
                          ],
                        )
                      : Txt(line),
                ),
            ] else if (loading)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: [
                    const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2.5, color: C.vivid),
                    ),
                    const SizedBox(width: 12),
                    Expanded(child: Txt.mute(context.t('consent_load'))),
                  ],
                ),
              )
            else ...[
              Txt(context.t('consent_none')),
              Btn(context.t('try_again'), () => context.act.loadTerms(again: true), plain: true),
            ],
          ],
        ),
      ),
    );
  }
}

class CardScreen extends StatefulWidget {
  const CardScreen({super.key});

  @override
  State<CardScreen> createState() => _CardScreenState();
}

class _CardScreenState extends State<CardScreen> {
  final _cam = GlobalKey<CameraBoxState>();
  bool _shooting = false, _taken = false, _front = true;

  /// Takes one photo, holds it on the screen while the server reads it, and goes back to the running camera for the
  /// other side or for another try.
  Future<void> _shoot() async {
    if (_shooting || context.act.busy) return;
    setState(() => _shooting = true);
    unawaited(HapticFeedback.mediumImpact());
    final flow = context.act, b = await _cam.currentState?.photo();
    if (b != null) {
      if (mounted) setState(() => _taken = true);
      await flow.sendCard(b);
      // Read well: this screen slides away with the photo still on it.
      if (flow.screen != Screen.cardFront && flow.screen != Screen.cardBack) {
        await Future<void>.delayed(const Duration(milliseconds: 500));
      }
    }
    if (!mounted) return;
    _cam.currentState?.live();
    setState(() => _shooting = _taken = false);
  }

  @override
  Widget build(BuildContext context) {
    final f = context.f, busy = _shooting || f.busy;
    // While this screen slides away, the title stays.
    if (f.stack.contains(Screen.cardFront)) _front = true;
    if (f.stack.contains(Screen.cardBack)) _front = false;
    final front = _front;
    return Frame(
      dark: true,
      scroll: false,
      title: context.t(front ? 'front_t' : 'back_t'),
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Txt(context.t('card_b'), align: TextAlign.center, color: const Color(0xFFD9CBC3)),
            const SizedBox(height: 18),
            // Wider than the card, so that all four corners fit.
            Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFFFF8A3D), width: 3),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: AspectRatio(
                  aspectRatio: 1.45,
                  child: CameraBox(
                    key: _cam,
                    front: false,
                    quality: ResolutionPreset.ultraHigh,
                    // Goes dark for the moment of the photo, like a shutter.
                    over: IgnorePointer(
                      child: AnimatedOpacity(
                        opacity: _shooting && !_taken ? .45 : 0,
                        duration: const Duration(milliseconds: 90),
                        child: const ColoredBox(color: Color(0xFF000000)),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Flexible(
              child: SizedBox(
                height: 84,
                child: busy
                    ? Column(
                        children: [
                          const SizedBox(width: 150, child: LinearProgressIndicator(color: Color(0xFFFF8A3D))),
                          const SizedBox(height: 10),
                          Txt.bold(context.t(_shooting && !_taken ? 'hold_still' : 'reading'), color: C.white),
                        ],
                      )
                    : const SingleChildScrollView(child: MsgBox(dark: true)),
              ),
            ),
          ],
        ),
      ),
      foot: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Tooltip(
            message: context.t('take_photo'),
            child: Material(
              color: busy ? const Color(0xFF6B5D55) : C.white,
              shape: const CircleBorder(side: BorderSide(color: Color(0xFFFF8A3D), width: 4)),
              clipBehavior: Clip.antiAlias,
              child: InkWell(onTap: busy ? null : _shoot, child: const SizedBox(width: 78, height: 78)),
            ),
          ),
          gap8,
          Txt(context.t('take_photo'), size: 14, color: const Color(0xFFD9CBC3)),
        ],
      ),
    );
  }
}

class ReviewScreen extends StatefulWidget {
  const ReviewScreen({super.key});

  @override
  State<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends State<ReviewScreen> {
  late final _boxes = {for (final e in context.act.fields.entries) e.key: TextEditingController(text: e.value.value)};

  @override
  void dispose() {
    for (final c in _boxes.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final f = context.f;
    return Frame(
      title: context.t('review_t'),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Steps(3),
          Txt.mute(context.t('review_b')),
          gap14,
          const MsgBox(),
          Rows([
            for (final k in kycFieldOrder)
              if (f.fields[k] case final v? when _boxes.containsKey(k)) _line(context, k, v),
          ]),
          gap14,
          const RetakeButtons(),
        ],
      ),
      foot: Btn(context.t('all_correct'), () {
        FocusScope.of(context).unfocus();
        context.act.confirmFields({for (final e in _boxes.entries) e.key: e.value.text});
      }),
    );
  }

  Widget _line(BuildContext context, String key, KycField v) {
    final check = v.needsReview && !v.edited;
    return ColoredBox(
      color: check ? const Color(0xFFFFF3EA) : C.white,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Txt.mute(context.t(key), size: 13)),
                if (check) Txt.bold(context.t('please_check'), size: 13, color: const Color(0xFFA33A00)),
              ],
            ),
            TextField(
              controller: _boxes[key],
              autocorrect: false,
              enableSuggestions: false,
              style: const TextStyle(fontSize: 17, height: 1.6, color: C.ink),
              decoration: const InputDecoration(
                isDense: true,
                contentPadding: EdgeInsets.symmetric(vertical: 8),
                border: InputBorder.none,
                focusedBorder: UnderlineInputBorder(borderSide: BorderSide(color: C.vivid, width: 1.6)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class RetakeButtons extends StatelessWidget {
  const RetakeButtons({super.key});

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(child: Btn(context.t('retake_front'), () => context.act.retake(front: true), line: true)),
      const SizedBox(width: 10),
      Expanded(child: Btn(context.t('retake_back'), () => context.act.retake(front: false), line: true)),
    ],
  );
}

class ReadyScreen extends StatelessWidget {
  const ReadyScreen({super.key});

  @override
  Widget build(BuildContext context) => Frame(
    body: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Steps(4),
        Txt.title(context.t('ready_t')),
        gap8,
        Txt.mute(context.t('ready_b')),
        gap14,
        const MsgBox(),
        Rows([
          for (final (icon, key) in const [
            (Icons.badge_outlined, 'done_card'),
            (Icons.fact_check_outlined, 'done_details'),
            (Icons.face_rounded, 'done_face'),
          ])
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Avatar('', icon: icon, color: C.green, back: C.greenBg),
                  const SizedBox(width: 12),
                  Expanded(child: Txt.bold(context.t(key))),
                  const Icon(Icons.check_rounded, color: C.green),
                ],
              ),
            ),
        ]),
        gap14,
        const RetakeButtons(),
      ],
    ),
    foot: Btn(context.t('send_details'), context.act.submitKyc),
  );
}

class WaitingScreen extends StatelessWidget {
  const WaitingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final f = context.f, no = f.me?.kyc == KycStatus.rejected;
    if (f.checking) return const _Checking();
    return Frame(
      head: const BrandBar(),
      body: Column(
        children: [
          Mark(
            no ? Icons.error_outline_rounded : Icons.schedule_rounded,
            color: no ? C.red : C.vivid,
            back: no ? C.redBg : C.tile,
          ),
          Txt.title(context.t(no ? 'rejected_t' : 'waiting_t'), align: TextAlign.center),
          gap8,
          if (!no) Txt.mute(context.t('waiting_b'), align: TextAlign.center),
          gap14,
          const MsgBox(),
          if (no && f.me!.reasons.isNotEmpty)
            Rows([
              for (final r in f.me!.reasons)
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      const Icon(Icons.error_outline_rounded, color: C.red, size: 21),
                      const SizedBox(width: 12),
                      Expanded(child: Txt.bold(reasonText(f.lang, r))),
                    ],
                  ),
                ),
            ]),
        ],
      ),
      foot: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (no)
            Btn(context.t('k_rejected_a'), context.act.openKyc)
          else
            Btn(context.t('check_status'), context.act.recheck),
          Btn(context.t('logout'), context.act.logout, plain: true),
        ],
      ),
    );
  }
}

/// The first seconds after sending: most requests are decided here, and the app goes on by itself.
class _Checking extends StatelessWidget {
  const _Checking();

  @override
  Widget build(BuildContext context) => Frame(
    head: const BrandBar(),
    body: Semantics(
      liveRegion: true,
      child: Column(
        children: [
          const SizedBox(height: 110),
          const SizedBox.square(
            dimension: 112,
            child: Stack(
              fit: StackFit.expand,
              children: [
                CircularProgressIndicator(strokeWidth: 4, color: C.vivid),
                Center(
                  child: Avatar('', icon: Icons.badge_outlined, size: 92, color: C.vivid),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Txt.title(context.t('check_t'), align: TextAlign.center),
          gap8,
          Txt.mute(context.t('check_b'), align: TextAlign.center),
        ],
      ),
    ),
  );
}
