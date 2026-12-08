import 'package:flutter/material.dart';

class CheckoutCelebrationSticker extends StatelessWidget {
  const CheckoutCelebrationSticker({super.key});

  static const _ink = Color(0xFF171717);
  static const _pink = Color(0xFFF276A5);
  static const _sun = Color(0xFFFFCF55);

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Stiker kucing merayakan waktu pulang',
      child: SizedBox(
        width: 204,
        height: 154,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned(
              top: 10,
              left: 28,
              child: Icon(Icons.auto_awesome_rounded, color: _sun, size: 25),
            ),
            Positioned(
              top: 18,
              right: 24,
              child: Icon(Icons.star_rounded, color: _sun, size: 27),
            ),
            Positioned(
              bottom: 12,
              right: 20,
              child: Icon(Icons.auto_awesome_rounded, color: _pink, size: 22),
            ),
            Container(
              width: 126,
              height: 126,
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                border: Border.all(color: _ink, width: 3),
                boxShadow: [
                  BoxShadow(
                    color: _pink.withValues(alpha: 0.18),
                    blurRadius: 16,
                    offset: const Offset(0, 7),
                  ),
                ],
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  const Text(
                    '\u{1F63A}',
                    style: TextStyle(fontSize: 88, height: 1),
                  ),
                  Positioned(
                    right: 3,
                    bottom: 5,
                    child: Container(
                      width: 38,
                      height: 38,
                      decoration: const BoxDecoration(
                        color: _pink,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.favorite_rounded,
                        color: Colors.white,
                        size: 23,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              bottom: 5,
              left: 28,
              child: Icon(Icons.favorite_rounded, color: _pink, size: 22),
            ),
          ],
        ),
      ),
    );
  }
}
