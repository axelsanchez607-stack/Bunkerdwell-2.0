import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/models.dart';
import '../theme.dart';
import '../widgets/bunker_logo.dart';
import '../widgets/premium.dart';

/// Confirmación elegante de cita agendada, con resumen y botón para
/// agregarla al calendario del usuario (Google Calendar o archivo .ics
/// para Apple/Outlook).
///
/// TODO(backend): al conectar Supabase/Firebase + correo transaccional
/// (Resend/SendGrid) y Zoom API:
///  - Enviar correo de confirmación automático a [Appointment.userEmail]
///    con resumen, .ics adjunto y, si es virtual, el enlace Zoom real
///    guardado en [Appointment.zoomLink].
///  - Hoy la confirmación se muestra en la app y el usuario agrega el
///    evento a su calendario con los botones de abajo.
class AppointmentConfirmScreen extends StatelessWidget {
  final Appointment appointment;
  const AppointmentConfirmScreen({super.key, required this.appointment});

  String get _when => DateFormat("EEEE d 'de' MMMM, HH:mm", 'es_MX')
      .format(appointment.dateTime);

  String get _details => appointment.isVirtual
      ? 'Cita virtual por Zoom con Bunkerdwell. El enlace de Zoom te '
          'llegará por correo antes de la cita.'
      : 'Cita presencial con Bunkerdwell en ${appointment.propertyAddress}.';

  String _stamp(DateTime d) =>
      DateFormat("yyyyMMdd'T'HHmmss").format(d.toUtc());

  Future<void> _googleCalendar() async {
    final start = appointment.dateTime;
    final end = start.add(const Duration(hours: 1));
    final uri = Uri.https('calendar.google.com', '/calendar/render', {
      'action': 'TEMPLATE',
      'text': 'Cita Bunkerdwell · ${appointment.propertyTitle}',
      'dates': '${_stamp(start)}/${_stamp(end)}',
      'details': _details,
      'location': appointment.isVirtual
          ? 'Zoom (enlace por correo)'
          : appointment.propertyAddress,
    });
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _ics() async {
    final start = appointment.dateTime;
    final end = start.add(const Duration(hours: 1));
    String esc(String s) =>
        s.replaceAll('\\', '\\\\').replaceAll(',', '\\,').replaceAll('\n', '\\n');
    final ics = [
      'BEGIN:VCALENDAR',
      'VERSION:2.0',
      'PRODID:-//Bunkerdwell//Citas//ES',
      'BEGIN:VEVENT',
      'UID:${appointment.id}@bunkerdwell.com',
      'DTSTAMP:${_stamp(DateTime.now())}Z',
      'DTSTART:${_stamp(start)}Z',
      'DTEND:${_stamp(end)}Z',
      'SUMMARY:${esc('Cita Bunkerdwell · ${appointment.propertyTitle}')}',
      'DESCRIPTION:${esc(_details)}',
      'LOCATION:${esc(appointment.isVirtual ? 'Zoom (enlace por correo)' : appointment.propertyAddress)}',
      'END:VEVENT',
      'END:VCALENDAR',
    ].join('\r\n');
    final uri = Uri.parse(
        'data:text/calendar;charset=utf-8,${Uri.encodeComponent(ics)}');
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final a = appointment;
    return Scaffold(
      appBar: AppBar(title: const Text('CITA CONFIRMADA')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const SizedBox(height: 12),
          const Center(child: BunkerLogo(size: 48, plaque: true)),
          const SizedBox(height: 20),
          Text('Tu cita está agendada',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 8),
          const Text(
            'Recibirás la confirmación en tu correo. Agrégala a tu '
            'calendario para no olvidarla.',
            textAlign: TextAlign.center,
            style: TextStyle(color: BunkerColors.stone),
          ),
          const SizedBox(height: 24),
          FadeSlideIn(
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(color: BunkerColors.gold),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _row(Icons.home_work_outlined, a.propertyTitle),
                  const SizedBox(height: 14),
                  _row(Icons.calendar_month_outlined, _when),
                  const SizedBox(height: 14),
                  _row(
                    a.isVirtual
                        ? Icons.videocam_outlined
                        : Icons.place_outlined,
                    a.isVirtual
                        ? 'Virtual por Zoom · el enlace te llegará por correo'
                        : 'Presencial · ${a.propertyAddress}',
                  ),
                  const SizedBox(height: 14),
                  _row(Icons.mail_outline, a.userEmail),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          PressScale(
            child: SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _googleCalendar,
                icon: const Icon(Icons.event_available_outlined),
                label: const Text('AGREGAR A GOOGLE CALENDAR'),
              ),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _ics,
              icon: const Icon(Icons.download_outlined),
              label: const Text('DESCARGAR .ICS (APPLE / OUTLOOK)'),
              style: OutlinedButton.styleFrom(
                foregroundColor: BunkerColors.black,
                side: const BorderSide(color: BunkerColors.gold, width: 2),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
              ),
            ),
          ),
          const SizedBox(height: 10),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Listo'),
          ),
        ],
      ),
    );
  }

  Widget _row(IconData icon, String text) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: BunkerColors.gold, size: 22),
          const SizedBox(width: 12),
          Expanded(
              child: Text(text,
                  style: const TextStyle(
                      fontSize: 15, fontWeight: FontWeight.w600))),
        ],
      );
}
