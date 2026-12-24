import 'package:flutter/material.dart';
import '../theme.dart';

/// Logo oficial de Bunkerdwell (el de bunkerdwell.com): wordmark
/// "BUNKERD WELL" con gráfico de edificios.
///
/// - [gold] true (default): versión dorada #C9A96A
///   (`assets/logo/logo_gold.png`), para fondos negros.
/// - [gold] false: versión blanca original (`assets/logo/logo.png`).
/// - [plaque] true: monta el logo sobre una placa negra con borde
///   dorado fino, para fondos claros (crema) donde el blanco/dorado
///   solo no se leería.
///
/// [size] es el ALTO del logo; el ancho se deriva de su proporción
/// oficial (397x125). El ícono de la app en el celular es otra cosa:
/// la "B" dorada sobre negro (assets/icon/icon.png).
class BunkerLogo extends StatelessWidget {
  final double size;
  final bool gold;
  final bool plaque;
  const BunkerLogo({
    super.key,
    this.size = 44,
    this.gold = true,
    this.plaque = false,
  });

  @override
  Widget build(BuildContext context) {
    final logo = Image.asset(
      gold ? 'assets/logo/logo_gold.png' : 'assets/logo/logo.png',
      height: size,
      fit: BoxFit.contain,
      semanticLabel: 'Bunkerdwell',
    );
    if (!plaque) return logo;
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: size * 0.42,
        vertical: size * 0.34,
      ),
      decoration: BoxDecoration(
        color: BunkerColors.black,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: BunkerColors.gold, width: 1),
      ),
      child: logo,
    );
  }
}

/// Logo oficial para el header (AppBar negra): wordmark dorado,
/// sin texto duplicado porque el logo ya trae el nombre.
class BunkerWordmark extends StatelessWidget {
  final double logoSize;
  final double fontSize;
  const BunkerWordmark({super.key, this.logoSize = 34, this.fontSize = 17});

  @override
  Widget build(BuildContext context) {
    return BunkerLogo(size: logoSize);
  }
}
