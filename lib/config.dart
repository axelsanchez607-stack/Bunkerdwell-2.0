/// Configuración central de Bunkerdwell.
///
/// ===================================================================
/// BACKEND SUPABASE — YA CONFIGURADO (proyecto "bunkerdwell" de Axel,
/// 2026-12-23). La publishable key es pública y segura en la app:
/// la seguridad real la dan las políticas RLS de supabase/schema.sql.
/// NUNCA poner aquí la secret/service_role key.
/// Con estos valores, main.dart activa SupabaseRepository: cuentas y
/// datos reales compartidos, verificación y aprobación en servidor.
/// Guía completa: README §16.
/// ===================================================================
const String supabaseUrl = 'https://csncxpmxasisrsazoesh.supabase.co';
const String supabaseAnonKey =
    'sb_publishable_ZUca2ho6tlLnrpIq_vaVHQ_iUTnMsJi';

/// ¿Ya se conectó el backend?
bool get isSupabaseConfigured =>
    supabaseUrl.trim().isNotEmpty && supabaseAnonKey.trim().isNotEmpty;

/// URL de regreso tras iniciar sesión con Google/Apple (OAuth).
/// Debe coincidir con el deep link configurado en Android/iOS y con
/// la lista de Redirect URLs en Supabase → Authentication → URL
/// Configuration. Ver README §16.
const String authRedirectUrl = 'com.bunkerdwell.app://login-callback';
///
/// [defaultCalendlyUrl] es el enlace de Calendly de Axel para agendar
/// citas (presenciales o virtuales: la modalidad la elige el cliente
/// en Calendly según la disponibilidad real de Axel). Axel puede
/// cambiarlo sin tocar código desde Panel Admin → "Enlace de Calendly";
/// ese valor guardado tiene prioridad sobre esta constante.
const String defaultCalendlyUrl =
    'https://calendly.com/axelsanchez607/bunkerdwell-asesoria';

/// Construye la URL de Calendly con prefill del usuario registrado
/// (Calendly acepta `name` y `email` por query string) y colores de
/// la marca. [propertyTitle] viaja como utm_content para identificar
/// de qué inmueble vino la cita en los reportes de Calendly.
Uri calendlyUri(
  String baseUrl, {
  String? name,
  String? email,
  String? propertyTitle,
}) {
  final base = Uri.parse(baseUrl.trim());
  final params = <String, String>{
    ...base.queryParameters,
    if (name != null && name.trim().isNotEmpty) 'name': name.trim(),
    if (email != null && email.trim().isNotEmpty) 'email': email.trim(),
    'hide_gdpr_banner': '1',
    'primary_color': 'c9a96a', // dorado Búnker Premium
    'utm_source': 'bunkerdwell_app',
    if (propertyTitle != null && propertyTitle.trim().isNotEmpty)
      'utm_content': propertyTitle.trim(),
  };
  return base.replace(queryParameters: params);
}
