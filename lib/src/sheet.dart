import 'package:flutter/material.dart';

/// 시트가 닫힌 이유.
enum PromoSheetResult { tapped, closed, dismissed }

/// 하단 시트 배너. 이미지 한 장(문구·버튼은 이미지에 그려 넣는다)과 닫기 버튼.
/// 이미지를 누르면 [PromoSheetResult.tapped], 닫기·바깥 탭·아래로 쓸어내리기는 [PromoSheetResult.closed],
/// [dismissLabel] 버튼("오늘 그만 보기" 등)은 [PromoSheetResult.dismissed].
///
/// [dismissLabel]이 있으면 이미지 아래에 `[dismissLabel]  |  [closeLabel]` 글자 버튼 줄을 두고 이미지 위 ✕는 없앤다.
/// 없으면 이미지 오른쪽 위 ✕로 닫는다.
Future<PromoSheetResult> showPromoSheet(
  BuildContext context, {
  required ImageProvider image,
  required double aspectRatio,
  required String semanticLabel,
  required String closeLabel,
  String? dismissLabel,
}) async {
  final result = await showModalBottomSheet<PromoSheetResult>(
    context: context,
    useRootNavigator: true,
    useSafeArea: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    // 뒤 화면을 가리는 농도. 앱 테마와 상관없이 모든 앱에서 같게 고정한다(Flutter 기본은 54%).
    barrierColor: Colors.black.withValues(alpha: 0.7),
    builder: (sheet) => PromoSheet(
      image: image,
      aspectRatio: aspectRatio,
      semanticLabel: semanticLabel,
      closeLabel: closeLabel,
      dismissLabel: dismissLabel,
      onTap: () => Navigator.pop(sheet, PromoSheetResult.tapped),
      onClose: () => Navigator.pop(sheet, PromoSheetResult.closed),
      onDismiss: () => Navigator.pop(sheet, PromoSheetResult.dismissed),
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
    this.dismissLabel,
    this.onDismiss,
  });

  final ImageProvider image;
  final double aspectRatio;
  final String semanticLabel;
  final String closeLabel;
  final VoidCallback onTap;
  final VoidCallback onClose;
  final String? dismissLabel;
  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final media = MediaQuery.of(context);
    // 가로가 넓은 기기(태블릿·가로 화면)에서는 배너가 화면을 다 덮지 않게 폭을 제한한다.
    final maxWidth = media.size.width.clamp(0.0, 520.0);
    final strong = dark ? Colors.white : const Color(0xFF16181C);
    final subtle = dark ? Colors.white60 : const Color(0xFF6B7280);
    // 시트는 화면 전체 크기라(배너는 그 아래쪽 일부) 배너 바깥을 눌러도 뒤의 어두운 막까지 닿지 않는다.
    // 그래서 배너 바깥 탭을 여기서 받아 닫고, 배너 안의 빈 곳을 누른 것은 닫히지 않게 삼킨다.
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onTap: onClose,
      child: Align(
        alignment: Alignment.bottomCenter,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth, maxHeight: media.size.height * 0.8),
          child: GestureDetector(excludeFromSemantics: true, onTap: () {}, child: _card(dark, media, strong, subtle)),
        ),
      ),
    );
  }

  Widget _card(bool dark, MediaQueryData media, Color strong, Color subtle) {
    return Material(
      color: dark ? const Color(0xFF16181C) : Colors.white,
      clipBehavior: Clip.antiAlias,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 이미지는 시트 폭을 꽉 채운다(위 모서리는 시트의 둥근 모서리로 잘린다). 손잡이는 두지 않는다.
          Flexible(
            child: Stack(
              children: [
                Semantics(
                  button: true,
                  label: semanticLabel,
                  child: GestureDetector(
                    onTap: onTap,
                    child: AspectRatio(
                      aspectRatio: aspectRatio,
                      child: Image(image: image, fit: BoxFit.cover, gaplessPlayback: true),
                    ),
                  ),
                ),
                if (dismissLabel == null)
                  Positioned(
                    top: 10,
                    right: 10,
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
          if (dismissLabel != null)
            Padding(
              padding: EdgeInsets.fromLTRB(16, 2, 16, 2 + media.padding.bottom),
              child: Row(
                children: [
                  _TextAction(label: dismissLabel!, onTap: onDismiss ?? onClose, color: subtle),
                  const Spacer(),
                  _TextAction(label: closeLabel, onTap: onClose, color: strong, bold: true),
                ],
              ),
            )
          else
            SizedBox(height: media.padding.bottom),
        ],
      ),
    );
  }
}

/// 시트 아래쪽 글자 버튼. 누를 수 있는 높이는 44pt.
class _TextAction extends StatelessWidget {
  const _TextAction({required this.label, required this.onTap, required this.color, this.bold = false});

  final String label;
  final VoidCallback onTap;
  final Color color;
  final bool bold;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Align(
            alignment: Alignment.center,
            widthFactor: 1,
            child: Text(
              label,
              style: TextStyle(fontSize: 14, color: color, fontWeight: bold ? FontWeight.w600 : FontWeight.w400),
            ),
          ),
        ),
      ),
    ),
  );
}
