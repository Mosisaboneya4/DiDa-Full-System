import 'dart:math' as math;

import 'package:dida_ui/dida_ui.dart';
import 'package:flutter/material.dart';

/// First-launch introduction for the passenger app.
///
/// This is presentation only: it does not touch auth, API, NFC, or app state
/// beyond the "intro seen" flag owned by [PassengerHome].
class PassengerIntro extends StatefulWidget {
  const PassengerIntro({super.key, required this.onDone});

  final VoidCallback onDone;

  @override
  State<PassengerIntro> createState() => _PassengerIntroState();
}

class _IntroSlide {
  const _IntroSlide({
    required this.image,
    required this.eyebrow,
    required this.title,
    required this.body,
  });

  final String image;
  final String eyebrow;
  final String title;
  final String body;
}

const _slides = <_IntroSlide>[
  _IntroSlide(
    image: 'assets/onboarding/tap_to_ride.png',
    eyebrow: 'Step 1 of 3',
    title: 'Tap. Ride.\nDone.',
    body: 'Pay your bus fare with your phone or DiDa card. No cash. No queues.',
  ),
  _IntroSlide(
    image: 'assets/onboarding/top_up.png',
    eyebrow: 'Step 2 of 3',
    title: 'Top up in\nseconds.',
    body: 'Add money instantly and keep your balance ready for every trip.',
  ),
  _IntroSlide(
    image: 'assets/onboarding/trip_history.png',
    eyebrow: 'Step 3 of 3',
    title: 'Every trip,\ntracked.',
    body: 'See your fares, routes, and spending — all in one place.',
  ),
];

class _PassengerIntroState extends State<PassengerIntro> {
  final _controller = PageController();
  int _index = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _next() {
    if (_index == _slides.length - 1) {
      widget.onDone();
      return;
    }
    _controller.nextPage(
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final last = _index == _slides.length - 1;

    return Scaffold(
      body: Stack(
        children: [
          const Positioned.fill(child: _IntroBackdrop()),
          SafeArea(
            child: Column(
              children: [
                _IntroHeader(showSkip: !last, onSkip: widget.onDone),
                Expanded(
                  child: PageView.builder(
                    controller: _controller,
                    itemCount: _slides.length,
                    onPageChanged: (index) => setState(() => _index = index),
                    itemBuilder: (context, index) => _IntroPage(
                      key: ValueKey(_slides[index].image),
                      slide: _slides[index],
                    ),
                  ),
                ),
                _IntroFooter(
                  index: _index,
                  count: _slides.length,
                  onNext: _next,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _IntroBackdrop extends StatelessWidget {
  const _IntroBackdrop();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(color: DidaColors.background),
      child: Stack(
        children: [
          Positioned(
            top: -150,
            right: -120,
            child: _Glow(
              size: 390,
              color: DidaColors.accent.withValues(alpha: 0.13),
            ),
          ),
          Positioned(
            bottom: -190,
            left: -150,
            child: _Glow(
              size: 420,
              color: DidaColors.accent.withValues(alpha: 0.06),
            ),
          ),
        ],
      ),
    );
  }
}

class _Glow extends StatelessWidget {
  const _Glow({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(colors: [color, color.withValues(alpha: 0)]),
        ),
      ),
    );
  }
}

class _IntroHeader extends StatelessWidget {
  const _IntroHeader({required this.showSkip, required this.onSkip});

  final bool showSkip;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 14, 0),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: DidaColors.accent,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              DidaIcons.bus,
              size: 21,
              color: DidaColors.onAccent,
            ),
          ),
          const SizedBox(width: 10),
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text.rich(
                TextSpan(
                  children: [
                    const TextSpan(text: 'DiDa'),
                    TextSpan(
                      text: '.',
                      style: TextStyle(color: DidaColors.accent),
                    ),
                  ],
                ),
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.9,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'PASSENGER',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  fontSize: 8.5,
                  letterSpacing: 1.9,
                  fontWeight: FontWeight.w600,
                  color: DidaColors.textSecondary,
                ),
              ),
            ],
          ),
          const Spacer(),
          AnimatedOpacity(
            duration: const Duration(milliseconds: 180),
            opacity: showSkip ? 1 : 0,
            child: IgnorePointer(
              ignoring: !showSkip,
              child: TextButton(
                onPressed: onSkip,
                style: TextButton.styleFrom(
                  foregroundColor: DidaColors.textSecondary,
                  minimumSize: const Size(48, 48),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                child: const Text('Skip'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _IntroPage extends StatelessWidget {
  const _IntroPage({super.key, required this.slide});

  final _IntroSlide slide;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final imageSize = math
            .min(constraints.maxWidth - 48, constraints.maxHeight * 0.66)
            .clamp(150.0, 380.0);

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            children: [
              Expanded(
                child: Center(
                  child: SizedBox(
                    width: imageSize,
                    height: imageSize,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Container(
                          width: imageSize * 0.82,
                          height: imageSize * 0.82,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: RadialGradient(
                              colors: [
                                DidaColors.accent.withValues(alpha: 0.16),
                                DidaColors.accent.withValues(alpha: 0.04),
                                DidaColors.accent.withValues(alpha: 0),
                              ],
                              stops: const [0, 0.55, 1],
                            ),
                          ),
                        ),
                        Image.asset(
                              slide.image,
                              width: imageSize,
                              height: imageSize,
                              fit: BoxFit.contain,
                              filterQuality: FilterQuality.high,
                            )
                            .animate(
                              onPlay: (controller) =>
                                  controller.repeat(reverse: true),
                            )
                            .moveY(
                              begin: 0,
                              end: -6,
                              duration: 3200.ms,
                              curve: Curves.easeInOut,
                            ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Align(
                alignment: Alignment.centerLeft,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      slide.eyebrow.toUpperCase(),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: DidaColors.accent,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.8,
                      ),
                    ),
                    const SizedBox(height: 9),
                    Text(
                      slide.title,
                      style: theme.textTheme.displayMedium?.copyWith(
                        fontSize: 38,
                        height: 1.05,
                        letterSpacing: -1.2,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      slide.body,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: DidaColors.textSecondary,
                        fontSize: 14.5,
                        height: 1.55,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
            ],
          ),
        );
      },
    );
  }
}

class _IntroFooter extends StatelessWidget {
  const _IntroFooter({
    required this.index,
    required this.count,
    required this.onNext,
  });

  final int index;
  final int count;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final last = index == count - 1;

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
      child: Column(
        children: [
          Row(
            children: [
              for (var i = 0; i < count; i++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  margin: const EdgeInsets.only(right: 6),
                  width: i == index ? 24 : 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: i == index ? DidaColors.accent : DidaColors.border,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          PrimaryButton(
            label: last ? 'Get started' : 'Next',
            icon: last ? DidaIcons.check : null,
            onPressed: onNext,
          ),
        ],
      ),
    );
  }
}
