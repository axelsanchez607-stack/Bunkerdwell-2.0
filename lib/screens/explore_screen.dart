import 'package:flutter/material.dart';
import '../data/repository.dart';
import '../models/models.dart';
import '../theme.dart';
import '../widgets/premium.dart';
import '../widgets/property_card.dart';
import 'auth_gate.dart';
import 'detail_screen.dart';

class ExploreScreen extends StatefulWidget {
  final BunkerdwellRepository repo;

  /// Navega a la pestaña Vender.
  final VoidCallback? onSell;

  /// Navega a registro con tipo de cuenta inmobiliaria preseleccionado.
  final VoidCallback? onAgency;

  const ExploreScreen({super.key, required this.repo, this.onSell, this.onAgency});
  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> {
  String _query = '';
  ListingType? _type;
  PropertyKind? _kind;
  int _minBedrooms = 0;
  double _maxPrice = 15000000;
  String _city = 'Todas';
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _showRentals() {
    setState(() => _type = ListingType.renta);
    if (_scroll.hasClients) {
      _scroll.animateTo(0,
          duration: const Duration(milliseconds: 450), curve: Curves.easeOut);
    }
  }

  @override
  Widget build(BuildContext context) {
    final all = widget.repo.properties;
    final cities = ['Todas', ...{for (final p in all) p.city}];
    final filtered = all.where((p) {
      final q = _query.toLowerCase();
      return (q.isEmpty ||
              '${p.title} ${p.neighborhood} ${p.city} ${p.address}'
                  .toLowerCase()
                  .contains(q)) &&
          (_type == null || p.type == _type) &&
          (_kind == null || p.kind == _kind) &&
          p.bedrooms >= _minBedrooms &&
          p.price <= _maxPrice &&
          (_city == 'Todas' || p.city == _city);
    }).toList();

    return ListView(
      controller: _scroll,
      padding: const EdgeInsets.all(16),
      children: [
        Text('Descubre inmuebles selectos',
            style: Theme.of(context).textTheme.headlineMedium),
        const Text('Casas de lujo, departamentos, locales comerciales y terrenos en las mejores zonas'),
        const SizedBox(height: 14),
        TextField(
          decoration: const InputDecoration(
            hintText: 'Buscar colonia, ciudad o propiedad…',
            prefixIcon: Icon(Icons.search),
          ),
          onChanged: (v) => setState(() => _query = v),
        ),
        const SizedBox(height: 12),
        Wrap(spacing: 8, children: [
          ChoiceChip(
            label: const Text('Venta y renta'),
            selected: _type == null,
            onSelected: (_) => setState(() => _type = null),
          ),
          ChoiceChip(
            label: const Text('Venta'),
            selected: _type == ListingType.venta,
            onSelected: (_) => setState(() => _type = ListingType.venta),
          ),
          ChoiceChip(
            label: const Text('Renta'),
            selected: _type == ListingType.renta,
            onSelected: (_) => setState(() => _type = ListingType.renta),
          ),
          for (final c in cities)
            ChoiceChip(
              label: Text(c),
              selected: _city == c,
              onSelected: (_) => setState(() => _city = c),
            ),
        ]),
        const SizedBox(height: 8),
        Wrap(spacing: 8, children: [
          ChoiceChip(
            label: const Text('Todos los inmuebles'),
            selected: _kind == null,
            onSelected: (_) => setState(() => _kind = null),
          ),
          for (final k in PropertyKind.values)
            ChoiceChip(
              label: Text(k.label),
              selected: _kind == k,
              onSelected: (_) => setState(() => _kind = k),
            ),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          const Text('Recámaras mín.'),
          const SizedBox(width: 8),
          for (final n in [0, 1, 2, 3])
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: ChoiceChip(
                label: Text(n == 0 ? 'Todas' : '$n+'),
                selected: _minBedrooms == n,
                onSelected: (_) => setState(() => _minBedrooms = n),
              ),
            ),
        ]),
        Row(children: [
          const Text('Precio máx.'),
          Expanded(
            child: Slider(
              value: _maxPrice,
              min: 500000,
              max: 15000000,
              divisions: 29,
              label: '\$${(_maxPrice / 1000000).toStringAsFixed(1)} MDP',
              onChanged: (v) => setState(() => _maxPrice = v),
            ),
          ),
          Text('\$${(_maxPrice / 1000000).toStringAsFixed(1)}M'),
        ]),
        const SizedBox(height: 8),
        if (filtered.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 40),
            child: Center(child: Text('Sin resultados con esos filtros.')),
          ),
        for (var i = 0; i < filtered.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: FadeSlideIn(
              index: i,
              child: PropertyCard(
              property: filtered[i],
              isFavorite: widget.repo.favorites.contains(filtered[i].id),
              onFavorite: () async {
                // Explorar es libre; guardar favorito pide cuenta y
                // al registrarse el favorito se guarda de inmediato.
                if (!widget.repo.favorites.contains(filtered[i].id) &&
                    !await ensureAccount(context, widget.repo,
                        reason:
                            'Crea tu cuenta para guardar tus inmuebles favoritos.')) {
                  return;
                }
                await widget.repo.toggleFavorite(filtered[i].id);
                if (mounted) setState(() {});
              },
              onTap: () => Navigator.push(
                context,
                PremiumPageRoute(
                  builder: (_) =>
                      DetailScreen(repo: widget.repo, property: filtered[i]),
                ),
              ),
              ),
            ),
          ),
        const SizedBox(height: 8),
        _CtaCard(
          icon: Icons.sell_outlined,
          title: '¿Tienes un inmueble para vender?',
          body:
              'Presenta tu propiedad ante compradores calificados. Cada publicación es revisada por Bunkerdwell para cuidar el nivel del marketplace.',
          actionLabel: 'PUBLICAR MI INMUEBLE',
          onTap: widget.onSell,
        ),
        _CtaCard(
          icon: Icons.key_outlined,
          title: '¿Buscas rentar?',
          body:
              'Explora residencias y espacios selectos en renta en las mejores zonas, con recorridos virtuales y atención personalizada.',
          actionLabel: 'VER INMUEBLES EN RENTA',
          onTap: _showRentals,
        ),
        _CtaCard(
          icon: Icons.apartment,
          title: '¿Eres una agencia inmobiliaria?',
          body:
              'Publica tu portafolio de lujo en Bunkerdwell, con verificación de cuenta, insignia profesional y revisión editorial de cada inmueble.',
          actionLabel: 'REGISTRAR MI AGENCIA',
          onTap: widget.onAgency,
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}

/// Bloque final de Explorar: tarjeta oscura con acento dorado.
class _CtaCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String body;
  final String actionLabel;
  final VoidCallback? onTap;
  const _CtaCard({
    required this.icon,
    required this.title,
    required this.body,
    required this.actionLabel,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: BunkerColors.black,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: BunkerColors.gold.withOpacity(0.55)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: BunkerColors.gold, size: 30),
            const SizedBox(height: 12),
            Text(title,
                style: Theme.of(context)
                    .textTheme
                    .headlineSmall
                    ?.copyWith(color: BunkerColors.cream)),
            const SizedBox(height: 8),
            Text(body,
                style: const TextStyle(color: BunkerColors.cream, height: 1.45)),
            const SizedBox(height: 16),
            PressScale(
              child: ElevatedButton(
                onPressed: onTap,
                child: Text(actionLabel),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
