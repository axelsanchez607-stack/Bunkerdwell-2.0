import 'dart:math' as math;
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../data/repository.dart';
import '../models/models.dart';
import '../theme.dart';
import '../widgets/premium.dart';
import '../widgets/property_card.dart';
import 'appointment_confirm_screen.dart';
import 'auth_gate.dart';
import 'calendly_screen.dart';
import 'virtual_tour_screen.dart';

class DetailScreen extends StatefulWidget {
  final BunkerdwellRepository repo;
  final Property property;
  const DetailScreen({super.key, required this.repo, required this.property});
  @override
  State<DetailScreen> createState() => _DetailScreenState();
}

class _DetailScreenState extends State<DetailScreen> {
  double _downPct = 20; // enganche %
  double _years = 20;
  double _rate = 10.5; // tasa anual %

  double get _monthly {
    final principal = widget.property.price * (1 - _downPct / 100);
    final r = _rate / 100 / 12;
    final n = _years * 12;
    if (r == 0) return principal / n;
    return principal * r / (1 - math.pow(1 + r, -n));
  }

  Future<void> _externalTour() async {
    final url = widget.property.externalTourUrl;
    if (url == null || url.isEmpty) return;
    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  }

  Future<void> _whatsapp() async {
    // Contactar requiere cuenta; explorar y el recorrido son libres.
    if (!await ensureAccount(context, widget.repo,
        reason: 'Crea tu cuenta para contactar a Bunkerdwell por este inmueble.')) {
      return;
    }
    if (!mounted) return;
    final text = Uri.encodeComponent(
        'Hola Bunkerdwell, me interesa: ${widget.property.title} (${widget.property.address})');
    final uri = Uri.parse('https://wa.me/5215511345285?text=$text');
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _schedule() async {
    // Agendar requiere cuenta; tras registrarse continúa aquí mismo.
    if (!await ensureAccount(context, widget.repo,
        reason: 'Crea tu cuenta para agendar tu cita.')) {
      return;
    }
    if (!mounted) return;
    // Camino principal: Calendly dentro de la app (disponibilidad
    // real de Axel, confirmación por correo automática). El flujo
    // interno queda como alternativa con "Prefiero agendar aquí".
    final result = await Navigator.of(context).push<CalendlyResult>(
      PremiumPageRoute(
        builder: (_) =>
            CalendlyScreen(repo: widget.repo, property: widget.property),
      ),
    );
    if (!mounted || result != CalendlyResult.useInternalFlow) return;
    await _scheduleInternal();
  }

  /// Agendado interno de respaldo: modalidad Zoom/presencial +
  /// fecha y hora, con confirmación y agregar a calendario.
  Future<void> _scheduleInternal() async {
    final user = widget.repo.user!;
    final mode = await _pickMode();
    if (mode == null || !mounted) return;
    final date = await showDatePicker(
      context: context,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 60)),
      initialDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
        context: context, initialTime: const TimeOfDay(hour: 11, minute: 0));
    if (time == null || !mounted) return;
    final appointment = Appointment(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      propertyId: widget.property.id,
      propertyTitle: widget.property.title,
      dateTime: DateTime(date.year, date.month, date.day, time.hour, time.minute),
      userEmail: user.email,
      mode: mode,
      propertyAddress:
          '${widget.property.address} · ${widget.property.neighborhood}, ${widget.property.city}',
    );
    await widget.repo.addAppointment(appointment);
    if (!mounted) return;
    // Confirmación elegante con resumen y agregar a calendario.
    // TODO(backend): enviar correo de confirmación automático (con
    // enlace Zoom si es virtual) al conectar el backend.
    await Navigator.of(context).push(PremiumPageRoute(
      builder: (_) => AppointmentConfirmScreen(appointment: appointment),
    ));
  }

  /// Elegir modalidad: virtual por Zoom o presencial en el inmueble.
  Future<AppointmentMode?> _pickMode() {
    return showModalBottomSheet<AppointmentMode>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('¿Cómo quieres tu cita?',
              style: Theme.of(ctx).textTheme.headlineSmall),
          const SizedBox(height: 18),
          _modeOption(
            ctx,
            icon: Icons.videocam_outlined,
            title: 'Virtual por Zoom',
            body: 'Recorre el inmueble en videollamada. El enlace de '
                'Zoom te llegará por correo.',
            mode: AppointmentMode.virtualZoom,
          ),
          const SizedBox(height: 12),
          _modeOption(
            ctx,
            icon: Icons.place_outlined,
            title: 'Presencial',
            body: 'Visita el inmueble en persona, acompañado por '
                'Bunkerdwell.',
            mode: AppointmentMode.presencial,
          ),
        ]),
      ),
    );
  }

  Widget _modeOption(
    BuildContext ctx, {
    required IconData icon,
    required String title,
    required String body,
    required AppointmentMode mode,
  }) =>
      PressScale(
        onTap: () => Navigator.pop(ctx, mode),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: BunkerColors.gold),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(children: [
            Icon(icon, color: BunkerColors.gold, size: 30),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: const TextStyle(
                            fontSize: 17, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Text(body,
                        style: const TextStyle(color: BunkerColors.stone)),
                  ]),
            ),
            const Icon(Icons.chevron_right, color: BunkerColors.gold),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final p = widget.property;
    final fav = widget.repo.favorites.contains(p.id);
    return Scaffold(
      appBar: AppBar(title: const Text('BUNKERDWELL')),
      body: ListView(
        children: [
          Stack(
            children: [
              SizedBox(
                height: 280,
                child: PageView(
                  children: [
                    for (var i = 0; i < p.photos.length; i++)
                      i == 0
                          ? Hero(
                              tag: 'property-photo-${p.id}',
                              child: CachedNetworkImage(
                                imageUrl: p.photos[i],
                                fit: BoxFit.cover,
                                placeholder: (_, __) => const ShimmerBox(),
                              ),
                            )
                          : CachedNetworkImage(
                              imageUrl: p.photos[i],
                              fit: BoxFit.cover,
                              placeholder: (_, __) => const ShimmerBox(),
                            ),
                  ],
                ),
              ),
              if (p.hasVirtualTour)
                Positioned(
                  left: 16, bottom: 16,
                  child: ElevatedButton.icon(
                    onPressed: () => Navigator.of(context).push(
                      PremiumPageRoute(
                        builder: (_) => VirtualTourScreen(
                          property: p,
                          onSchedule: _schedule,
                        ),
                      ),
                    ),
                    icon: const Icon(Icons.threesixty),
                    label: const Text('RECORRIDO VIRTUAL'),
                  ),
                )
              else
                Positioned(
                  left: 16, bottom: 16,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 9),
                    decoration: BoxDecoration(
                      color: BunkerColors.black.withOpacity(0.72),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: BunkerColors.gold),
                    ),
                    child: const Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.threesixty,
                          color: BunkerColors.gold, size: 18),
                      SizedBox(width: 6),
                      Text('Recorrido virtual próximamente',
                          style: TextStyle(
                              color: BunkerColors.cream, fontSize: 13)),
                    ]),
                  ),
                ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Expanded(
                    child: Text(formatPrice(p),
                        style: const TextStyle(
                            fontSize: 26, fontWeight: FontWeight.w800)),
                  ),
                  IconButton(
                    onPressed: () async {
                      if (!fav &&
                          !await ensureAccount(context, widget.repo,
                              reason:
                                  'Crea tu cuenta para guardar este inmueble en favoritos.')) {
                        return;
                      }
                      await widget.repo.toggleFavorite(p.id);
                      if (mounted) setState(() {});
                    },
                    icon: Icon(fav ? Icons.favorite : Icons.favorite_border,
                        color: BunkerColors.gold, size: 30),
                  ),
                ]),
                Text(p.title, style: Theme.of(context).textTheme.headlineSmall),
                Text('${p.address} · ${p.neighborhood}, ${p.city}',
                    style: const TextStyle(color: BunkerColors.stone)),
                const SizedBox(height: 10),
                Text(
                    '${p.kind.label} · ${p.bedrooms} recámaras · ${p.bathrooms} baños · ${p.areaM2.toStringAsFixed(0)} m²'),
                const SizedBox(height: 14),
                _publisherCard(p),
                if (p.externalTourUrl != null &&
                    p.externalTourUrl!.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _externalTour,
                      icon: const Icon(Icons.vrpano_outlined),
                      label: const Text('RECORRIDO VIRTUAL EXTERNO'),
                    ),
                  ),
                ],
                if (p.description.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(p.description),
                ],
                if (p.amenities.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Text('Amenidades',
                      style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 8),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final a in p.amenities) Chip(label: Text(a)),
                  ]),
                ],
                const SizedBox(height: 24),
                Text('Calculadora hipotecaria',
                    style: Theme.of(context).textTheme.titleLarge),
                _slider('Enganche ${_downPct.toStringAsFixed(0)}%', _downPct,
                    0, 60, (v) => setState(() => _downPct = v)),
                _slider('Plazo ${_years.toStringAsFixed(0)} años', _years, 5,
                    30, (v) => setState(() => _years = v)),
                _slider('Tasa ${_rate.toStringAsFixed(1)}% anual', _rate, 5,
                    16, (v) => setState(() => _rate = v)),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: BunkerColors.black,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(
                    'Mensualidad estimada: ${NumberFormat.currency(locale: 'es_MX', symbol: '\$', decimalDigits: 0).format(_monthly)}',
                    style: const TextStyle(
                        color: BunkerColors.gold,
                        fontSize: 18, fontWeight: FontWeight.w800),
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _schedule,
                    icon: const Icon(Icons.calendar_month),
                    label: const Text('AGENDAR CITA'),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _whatsapp,
                    icon: const Icon(Icons.chat),
                    label: const Text('WHATSAPP BUNKERDWELL'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: BunkerColors.black,
                      side: const BorderSide(color: BunkerColors.gold, width: 2),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14)),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Quién publica: inmobiliaria o vendedor independiente, con
  /// insignia Verificado cuando Axel verificó la cuenta.
  Widget _publisherCard(Property p) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: BunkerColors.gold),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(children: [
          CircleAvatar(
            backgroundColor: BunkerColors.black,
            child: Icon(
              p.publisherType == AccountType.inmobiliaria
                  ? Icons.apartment
                  : Icons.person,
              color: BunkerColors.gold,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Flexible(
                      child: Text(p.publisherName,
                          style: const TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 16)),
                    ),
                    if (p.publisherVerified) ...[
                      const SizedBox(width: 6),
                      const Icon(Icons.verified,
                          color: BunkerColors.gold, size: 18),
                    ],
                  ]),
                  Text(
                    p.publisherVerified
                        ? '${p.publisherType.publisherLabel} · Verificado'
                        : p.publisherType.publisherLabel,
                    style: const TextStyle(color: BunkerColors.stone),
                  ),
                ]),
          ),
        ]),
      );

  Widget _slider(String label, double value, double min, double max,
          ValueChanged<double> onChanged) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label),
        Slider(value: value, min: min, max: max, onChanged: onChanged),
      ]);
}
