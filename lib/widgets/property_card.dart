import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/models.dart';
import '../theme.dart';
import 'premium.dart';

final _money = NumberFormat.currency(locale: 'es_MX', symbol: '\$', decimalDigits: 0);
String formatPrice(Property p) =>
    '${_money.format(p.price)}${p.type == ListingType.renta ? ' /mes' : ''}';

class PropertyCard extends StatefulWidget {
  final Property property;
  final bool isFavorite;
  final VoidCallback onTap;
  final VoidCallback onFavorite;
  const PropertyCard({
    super.key,
    required this.property,
    required this.isFavorite,
    required this.onTap,
    required this.onFavorite,
  });

  @override
  State<PropertyCard> createState() => _PropertyCardState();
}

class _PropertyCardState extends State<PropertyCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final p = widget.property;
    return AnimatedScale(
      scale: _pressed ? 0.98 : 1,
      duration: const Duration(milliseconds: 160),
      curve: Curves.easeOut,
      child: Card(
      color: Colors.white,
      elevation: 2,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: InkWell(
        onTap: widget.onTap,
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                AspectRatio(
                  aspectRatio: 16 / 10,
                  child: p.photos.isEmpty
                      ? Container(color: BunkerColors.black)
                      : Hero(
                          tag: 'property-photo-${p.id}',
                          child: CachedNetworkImage(
                            imageUrl: p.photos.first,
                            fit: BoxFit.cover,
                            placeholder: (_, __) => const ShimmerBox(),
                            errorWidget: (_, __, ___) =>
                                Container(color: BunkerColors.black),
                          ),
                        ),
                ),
                if (p.featured)
                  Positioned(
                    left: 12, top: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: BunkerColors.gold,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Text('DESTACADO',
                          style: TextStyle(
                              fontSize: 11, fontWeight: FontWeight.w800,
                              letterSpacing: 1, color: BunkerColors.black)),
                    ),
                  ),
                if (p.hasVirtualTour)
                  Positioned(
                    left: 12, bottom: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 9, vertical: 4),
                      decoration: BoxDecoration(
                        color: BunkerColors.black.withOpacity(0.78),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(Icons.threesixty,
                            color: BunkerColors.gold, size: 15),
                        SizedBox(width: 4),
                        Text('360° / Video',
                            style: TextStyle(
                                fontSize: 11, fontWeight: FontWeight.w700,
                                color: BunkerColors.cream)),
                      ]),
                    ),
                  ),
                Positioned(
                  right: 6, top: 6,
                  child: IconButton(
                    onPressed: widget.onFavorite,
                    icon: Icon(
                      widget.isFavorite ? Icons.favorite : Icons.favorite_border,
                      color: widget.isFavorite ? BunkerColors.gold : Colors.white,
                    ),
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(formatPrice(p),
                      style: const TextStyle(
                          fontSize: 19, fontWeight: FontWeight.w800,
                          color: BunkerColors.black)),
                  const SizedBox(height: 4),
                  Text(p.title,
                      style: Theme.of(context).textTheme.titleLarge,
                      maxLines: 2, overflow: TextOverflow.ellipsis),
                  Text('${p.neighborhood} · ${p.city}',
                      style: const TextStyle(color: BunkerColors.stone)),
                  const SizedBox(height: 8),
                  Wrap(spacing: 14, children: [
                    _spec(Icons.bed_outlined, '${p.bedrooms} rec.'),
                    _spec(Icons.bathtub_outlined, '${p.bathrooms} baños'),
                    _spec(Icons.square_foot_outlined, '${p.areaM2.toStringAsFixed(0)} m²'),
                    _spec(Icons.sell_outlined,
                        p.type == ListingType.venta ? 'Venta' : 'Renta'),
                  ]),
                ],
              ),
            ),
          ],
        ),
      ),
      ),
    );
  }

  Widget _spec(IconData icon, String text) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 17, color: BunkerColors.gold),
          const SizedBox(width: 4),
          Text(text, style: const TextStyle(fontSize: 13)),
        ],
      );
}
