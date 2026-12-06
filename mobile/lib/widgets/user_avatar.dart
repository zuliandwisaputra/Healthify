import 'package:flutter/material.dart';

/// Foto profil Google, atau inisial di atas gradasi lime → kuning bila tidak
/// ada. Bentuk kotak membulat (gaya "Daun").
class UserAvatar extends StatelessWidget {
  const UserAvatar({
    super.key,
    required this.name,
    this.imageUrl,
    this.size = 48,
    this.onTap,
    this.semanticLabel,
  });

  final String name;
  final String? imageUrl;
  final double size;
  final VoidCallback? onTap;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final initial = name.trim().isEmpty ? '?' : name.trim()[0].toUpperCase();
    final radius = BorderRadius.circular(size * 0.35);
    final avatar = Container(
      width: size,
      height: size,
      decoration: ShapeDecoration(
        shape: RoundedSuperellipseBorder(borderRadius: radius),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFD9F99D), Color(0xFFFDE68A)],
        ),
      ),
      child: ClipRSuperellipse(
        borderRadius: radius,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Center(
              child: Text(
                initial,
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: size * 0.4,
                  color: const Color(0xFF365314),
                ),
              ),
            ),
            if (imageUrl != null)
              Image.network(
                imageUrl!,
                fit: BoxFit.cover,
                // Gagal memuat (offline) → tetap tampil inisial.
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
          ],
        ),
      ),
    );
    if (onTap == null) return ExcludeSemantics(child: avatar);
    return Semantics(
      button: true,
      label: semanticLabel,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        customBorder: RoundedSuperellipseBorder(borderRadius: radius),
        child: avatar,
      ),
    );
  }
}
