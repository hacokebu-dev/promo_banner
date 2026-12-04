import 'package:flutter/material.dart';

/// 시트가 닫힌 이유.
enum PromoSheetResult { tapped, closed }

/// 하단 시트 배너. 이미지 한 장(문구·버튼은 이미지에 그려 넣는다)과 닫기 버튼.
/// 이미지를 누르면 [PromoSheetResult.tapped], 닫기·바깥 탭·아래로 쓸어내리기는 [PromoSheetResult.closed].
Future<PromoSheetResult> showPromoSheet(
  BuildContext context, {
  required ImageProvider image,
  required double aspectRatio,
  required String semanticLabel,
  required String closeLabel,
}) async {
  final result = await showModalBottomSheet<PromoSheetResult>(
    context: context,
    useRootNavigator: true,
    useSafeArea: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheet) => PromoSheet(
      image: image,
      aspectRatio: aspectRatio,
      semanticLabel: semanticLabel,
      closeLabel: closeLabel,
      onTap: () => Navigator.pop(sheet, PromoSheetResult.tapped),
      onClose: () => Navigator.pop(sheet, PromoSheetResult.closed),
    ),
  );
  return result ?? PromoSheetResult.closed;
}

class PromoSheet extends StatelessWidget {
  const PromoSheet({
    super.key,
    required this.image,
    required this.aspectRatio,
    required this.semanticLabel,
    required this.closeLabel,
    required this.onTap,
    required this.onClose,
  });

  final ImageProvider image;
  final double aspectRatio;
  final String semanticLabel;
  final String closeLabel;
  final VoidCallback onTap;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final media = MediaQuery.of(context);
    // 가로가 넓은 기기(태블릿·가로 화면)에서는 배너가 화면을 다 덮지 않게 폭을 제한한다.
    final maxWidth = media.size.width.clamp(0.0, 520.0);
    return Align(
      alignment: Alignment.bottomCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth, maxHeight: media.size.height * 0.8),
        child: Material(
          color: dark ? const Color(0xFF16181C) : Colors.white,
          clipBehavior: Clip.antiAlias,
          shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
          child: Padding(
            padding: EdgeInsets.fromLTRB(16, 10, 16, 16 + media.padding.bottom),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // 손잡이: 아래로 쓸어내려 닫을 수 있음을 알린다.
                Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: dark ? Colors.white24 : Colors.black26,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 12),
                Flexible(
                  child: Stack(
                    children: [
                      Semantics(
                        button: true,
                        label: semanticLabel,
                        child: GestureDetector(
                          onTap: onTap,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: AspectRatio(
                              aspectRatio: aspectRatio,
                              child: Image(image: image, fit: BoxFit.cover, gaplessPlayback: true),
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        top: 8,
                        right: 8,
                        child: Semantics(
                          button: true,
                          label: closeLabel,
                          child: GestureDetector(
                            onTap: onClose,
                            behavior: HitTestBehavior.opaque,
                            // 눈에 보이는 원은 작게, 누를 수 있는 영역은 44pt로.
                            child: SizedBox(
                              width: 44,
                              height: 44,
                              child: Center(
                                child: Container(
                                  width: 30,
                                  height: 30,
                                  decoration: const BoxDecoration(color: Color(0x99000000), shape: BoxShape.circle),
                                  child: const Icon(Icons.close_rounded, color: Colors.white, size: 18),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
