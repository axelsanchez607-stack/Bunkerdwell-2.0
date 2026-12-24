import 'dart:async';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config.dart';
import '../models/models.dart';
import 'repository.dart';

/// Backend real de Bunkerdwell con Supabase.
///
/// Se activa solo cuando [supabaseUrl] y [supabaseAnonKey] están
/// pegados en lib/config.dart (main.dart decide; si están vacíos la
/// app usa [LocalRepository] y funciona como hoy).
///
/// Las reglas de negocio NO viven aquí: están en el servidor
/// (supabase/schema.sql, Row Level Security + triggers):
///  - Axel (axelsanchez607@gmail.com) es el único administrador.
///  - Solo cuentas verificadas tipo publicador publican, y cada
///    publicación nace pendiente hasta que Axel la aprueba.
///  - Tipo de cuenta inmutable; nadie se verifica a sí mismo.
///  - Público solo ve propiedades aprobadas; favoritos/citas propios.
///
/// Auth: correo + contraseña real y Google/Apple vía Supabase OAuth
/// (configuración de proveedores y deep link: README §16). La sesión
/// persiste entre aperturas (supabase_flutter la guarda en el equipo).
class SupabaseRepository extends BunkerdwellRepository {
  SupabaseClient get _db => Supabase.instance.client;

  List<Property> _properties = [];
  UserProfile? _user;
  List<UserProfile> _users = [];
  Set<String> _favorites = {};
  List<Appointment> _appointments = [];
  List<ValuationRequest> _valuations = [];
  bool _welcomeSeen = false;
  String _calendlyUrl = defaultCalendlyUrl;
  StreamSubscription<AuthState>? _authSub;

  @override
  bool get backendEnabled => true;
  @override
  List<Property> get allProperties => List.unmodifiable(_properties);
  @override
  List<Property> get properties =>
      _properties.where((p) => p.status == PropertyStatus.aprobada).toList();
  @override
  List<Property> get pendingProperties =>
      _properties.where((p) => p.status == PropertyStatus.pendiente).toList();
  @override
  List<Property> get myProperties => _user == null
      ? []
      : _properties.where((p) => p.ownerEmail == _user!.email).toList();
  @override
  UserProfile? get user => _user;
  @override
  List<UserProfile> get registeredUsers => _users;
  @override
  Set<String> get favorites => _favorites;
  @override
  List<Appointment> get appointments => _appointments;
  @override
  List<ValuationRequest> get valuations => _valuations;
  @override
  bool get welcomeSeen => _welcomeSeen;
  @override
  String get calendlyUrl => _calendlyUrl;

  @override
  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    _welcomeSeen = prefs.getBool('welcome_seen') ?? false;
    final savedCalendly = prefs.getString('calendly_url');
    if (savedCalendly != null && savedCalendly.trim().isNotEmpty) {
      _calendlyUrl = savedCalendly.trim();
    }
    // Sesión persistente: si ya había sesión, se restaura sola.
    _authSub ??= _db.auth.onAuthStateChange.listen((_) => _refresh());
    await _refresh();
  }

  /// Recarga perfil y datos según la sesión actual. RLS decide qué
  /// filas puede ver cada quien (público: aprobadas; dueño: las suyas;
  /// Axel: todo), así que basta pedir las tablas.
  Future<void> _refresh() async {
    try {
      final authUser = _db.auth.currentUser;
      if (authUser == null) {
        _user = null;
        _users = [];
        _favorites = {};
        _appointments = [];
        _valuations = [];
      } else {
        final row = await _db
            .from('profiles')
            .select()
            .eq('id', authUser.id)
            .maybeSingle();
        _user = row == null ? null : _profileFromRow(row);
      }
      final props = await _db
          .from('properties')
          .select()
          .order('created_at', ascending: false);
      _properties = props.map(_propertyFromRow).toList();
      if (_user != null) {
        final favs = await _db.from('favorites').select('property_id');
        _favorites =
            favs.map((r) => r['property_id'] as String).toSet();
        final appts = await _db
            .from('appointments')
            .select()
            .order('date_time', ascending: true);
        _appointments = appts.map(_appointmentFromRow).toList();
        final vals = await _db
            .from('valuations')
            .select()
            .order('created_at', ascending: false);
        _valuations = vals.map(_valuationFromRow).toList();
        if (_user!.isAdmin) {
          final users = await _db
              .from('profiles')
              .select()
              .order('created_at', ascending: true);
          _users = users.map(_profileFromRow).toList();
        } else {
          _users = [_user!];
        }
      }
    } catch (_) {
      // Sin red o backend recién creado: la app abre con lo que tenga
      // en memoria y reintenta en la próxima acción/recarga.
    }
    notifyListeners();
  }

  // -------------------------------------------------------------------
  // Auth
  // -------------------------------------------------------------------
  @override
  Future<String?> signUpWithPassword(
      UserProfile profile, String password) async {
    try {
      final res = await _db.auth.signUp(
        email: profile.email.trim().toLowerCase(),
        password: password,
        // El trigger handle_new_user crea el profile con estos datos;
        // el tipo de cuenta queda fijo desde aquí.
        data: {
          'name': profile.name,
          'phone': profile.phone,
          'account_type': _accountTypeDb(profile.accountType),
        },
        emailRedirectTo: authRedirectUrl,
      );
      if (res.session == null) {
        return 'Cuenta creada. Revisa tu correo y confirma tu cuenta '
            'para entrar.';
      }
      await _refresh();
      return null;
    } on AuthException catch (e) {
      return _authErrorEs(e.message);
    } catch (_) {
      return 'No se pudo crear la cuenta. Revisa tu conexión e inténtalo de nuevo.';
    }
  }

  @override
  Future<String?> signInWithPassword(String email, String password) async {
    try {
      await _db.auth.signInWithPassword(
        email: email.trim().toLowerCase(),
        password: password,
      );
      await _refresh();
      return null;
    } on AuthException catch (e) {
      return _authErrorEs(e.message);
    } catch (_) {
      return 'No se pudo iniciar sesión. Revisa tu conexión e inténtalo de nuevo.';
    }
  }

  /// Google/Apple vía Supabase OAuth: abre el navegador del sistema y
  /// regresa por el deep link [authRedirectUrl]. Requiere activar el
  /// proveedor en Supabase → Authentication → Providers (README §16).
  /// Con OAuth el profile nace como comprador; si la persona es
  /// inmobiliaria/vendedor, Axel ajusta el tipo tras su solicitud
  /// por correo (regla de tipo de cuenta fijo).
  @override
  Future<String?> signInWithOAuth(String provider) async {
    try {
      final ok = await _db.auth.signInWithOAuth(
        provider == 'apple' ? OAuthProvider.apple : OAuthProvider.google,
        redirectTo: authRedirectUrl,
        authScreenLaunchMode: LaunchMode.externalApplication,
      );
      return ok
          ? null
          : 'No se pudo abrir el inicio de sesión con $provider.';
    } on AuthException catch (e) {
      return _authErrorEs(e.message);
    } catch (_) {
      return 'No se pudo iniciar sesión con $provider. '
          'Revisa que el proveedor esté activado en Supabase.';
    }
  }

  String _authErrorEs(String message) {
    final m = message.toLowerCase();
    if (m.contains('already registered') || m.contains('already exists')) {
      return 'Ese correo ya tiene cuenta. Inicia sesión.';
    }
    if (m.contains('invalid login credentials')) {
      return 'Correo o contraseña incorrectos.';
    }
    if (m.contains('email not confirmed')) {
      return 'Confirma tu correo primero: te enviamos un enlace.';
    }
    if (m.contains('password')) {
      return 'La contraseña debe tener al menos 6 caracteres.';
    }
    return message;
  }

  @override
  Future<void> signOut() async {
    await _db.auth.signOut();
    _user = null;
    await _refresh();
  }

  /// Actualiza nombre/teléfono del propio perfil. El tipo de cuenta y
  /// la verificación NO se tocan: el servidor los protege por trigger.
  @override
  Future<void> saveUser(UserProfile user) async {
    final authUser = _db.auth.currentUser;
    if (authUser == null) return;
    await _db.from('profiles').update({
      'name': user.name,
      'phone': user.phone,
    }).eq('id', authUser.id);
    await _refresh();
  }

  // -------------------------------------------------------------------
  // Propiedades
  // -------------------------------------------------------------------
  @override
  Future<void> publishProperty(Property p) async {
    // Nace pendiente en el servidor (trigger), con snapshot del
    // publicador desde su profile verificado.
    await _db.from('properties').insert(_propertyToRow(p));
    await _refresh();
  }

  @override
  Future<void> updateProperty(Property p) async {
    // Editar regresa la publicación a revisión (trigger en servidor).
    await _db.from('properties').update(_propertyToRow(p)).eq('id', p.id);
    await _refresh();
  }

  @override
  Future<void> adminSaveProperty(Property p) async {
    // Solo Axel: RLS + trigger le permiten publicar al instante.
    await _db.from('properties').upsert(_propertyToRow(p, admin: true));
    await _refresh();
  }

  @override
  Future<void> deleteProperty(String id) async {
    await _db.from('properties').delete().eq('id', id);
    await _refresh();
  }

  @override
  Future<void> setPropertyStatus(String id, PropertyStatus s,
      {String? feedback}) async {
    await _db.from('properties').update({
      'status': s.name,
      'admin_feedback': s == PropertyStatus.aprobada ? null : feedback,
    }).eq('id', id);
    await _refresh();
  }

  @override
  Future<void> setUserVerified(String email, bool verified) async {
    await _db
        .from('profiles')
        .update({'verified': verified}).eq('email', email.toLowerCase());
    // La insignia de sus publicaciones sigue el estado de la cuenta.
    await _db
        .from('properties')
        .update({'publisher_verified': verified}).eq('owner_email', email);
    await _refresh();
  }

  // -------------------------------------------------------------------
  // Favoritos, citas, valuaciones
  // -------------------------------------------------------------------
  @override
  Future<void> toggleFavorite(String propertyId) async {
    final authUser = _db.auth.currentUser;
    if (authUser == null) return;
    if (_favorites.contains(propertyId)) {
      await _db
          .from('favorites')
          .delete()
          .eq('user_id', authUser.id)
          .eq('property_id', propertyId);
    } else {
      await _db.from('favorites').insert({
        'user_id': authUser.id,
        'property_id': propertyId,
      });
    }
    await _refresh();
  }

  @override
  Future<void> addAppointment(Appointment a) async {
    final authUser = _db.auth.currentUser;
    if (authUser == null) return;
    await _db.from('appointments').insert({
      'id': a.id,
      'user_id': authUser.id,
      'user_email': a.userEmail,
      'property_id': a.propertyId,
      'property_title': a.propertyTitle,
      'property_address': a.propertyAddress,
      'date_time': a.dateTime.toUtc().toIso8601String(),
      'mode': a.isVirtual ? 'zoom' : 'presencial',
      'zoom_link': a.zoomLink,
      'confirmation_email_sent': a.confirmationEmailSent,
    });
    await _refresh();
  }

  @override
  Future<void> cancelAppointment(String id) async {
    await _db.from('appointments').delete().eq('id', id);
    await _refresh();
  }

  @override
  Future<void> addValuation(ValuationRequest v) async {
    final authUser = _db.auth.currentUser;
    if (authUser == null) return;
    await _db.from('valuations').insert({
      'id': v.id,
      'user_id': authUser.id,
      'user_email': v.userEmail,
      'address': v.address,
      'city': v.city,
      'area_m2': v.areaM2,
    });
    await _refresh();
  }

  // -------------------------------------------------------------------
  // Preferencias locales (bienvenida y enlace de Calendly de Axel)
  // -------------------------------------------------------------------
  @override
  Future<void> markWelcomeSeen() async {
    _welcomeSeen = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('welcome_seen', true);
    notifyListeners();
  }

  @override
  Future<void> setCalendlyUrl(String url) async {
    final clean = url.trim();
    _calendlyUrl = clean.isEmpty ? defaultCalendlyUrl : clean;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('calendly_url', _calendlyUrl);
    notifyListeners();
  }

  @override
  void dispose() {
    _authSub?.cancel();
    super.dispose();
  }

  // -------------------------------------------------------------------
  // Mapeo filas <-> modelos
  // -------------------------------------------------------------------
  String _accountTypeDb(AccountType t) => switch (t) {
        AccountType.inmobiliaria => 'inmobiliaria',
        AccountType.vendedorIndependiente => 'vendedor_independiente',
        AccountType.comprador => 'comprador',
        AccountType.comprarYVender => 'comprar_y_vender',
      };

  AccountType _accountTypeFromDb(String? v) => switch (v) {
        'inmobiliaria' => AccountType.inmobiliaria,
        'vendedor_independiente' => AccountType.vendedorIndependiente,
        'comprar_y_vender' => AccountType.comprarYVender,
        _ => AccountType.comprador,
      };

  String _kindDb(PropertyKind k) => switch (k) {
        PropertyKind.casa => 'casa',
        PropertyKind.departamento => 'departamento',
        PropertyKind.localComercial => 'local_comercial',
        PropertyKind.terreno => 'terreno',
        PropertyKind.oficina => 'oficina',
        PropertyKind.bodega => 'bodega',
      };

  PropertyKind _kindFromDb(String? v) => switch (v) {
        'casa' => PropertyKind.casa,
        'local_comercial' => PropertyKind.localComercial,
        'terreno' => PropertyKind.terreno,
        'oficina' => PropertyKind.oficina,
        'bodega' => PropertyKind.bodega,
        _ => PropertyKind.departamento,
      };

  UserProfile _profileFromRow(Map<String, dynamic> r) => UserProfile(
        name: r['name'] as String? ?? '',
        email: r['email'] as String? ?? '',
        phone: r['phone'] as String? ?? '',
        accountType: _accountTypeFromDb(r['account_type'] as String?),
        verified: r['verified'] as bool? ?? false,
      );

  Map<String, dynamic> _propertyToRow(Property p, {bool admin = false}) => {
        'id': p.id,
        'title': p.title,
        'city': p.city,
        'neighborhood': p.neighborhood,
        'address': p.address,
        'price': p.price,
        'type': p.type.name,
        'kind': _kindDb(p.kind),
        'bedrooms': p.bedrooms,
        'bathrooms': p.bathrooms,
        'area_m2': p.areaM2,
        'photos': p.photos,
        'amenities': p.amenities,
        'description': p.description,
        'featured': p.featured,
        'status': p.status.name,
        'admin_feedback': p.adminFeedback,
        'video_url': p.videoUrl,
        'panorama360_urls': p.panorama360Urls,
        'external_tour_url': p.externalTourUrl,
        'owner_email': p.ownerEmail,
        'publisher_name': p.publisherName,
        'publisher_type': _accountTypeDb(p.publisherType),
        'publisher_verified': p.publisherVerified,
        if (admin && _db.auth.currentUser != null)
          'publisher_id': _db.auth.currentUser!.id,
      };

  Property _propertyFromRow(Map<String, dynamic> r) => Property(
        id: r['id'] as String,
        title: r['title'] as String? ?? '',
        city: r['city'] as String? ?? 'Ciudad de México',
        neighborhood: r['neighborhood'] as String? ?? '',
        address: r['address'] as String? ?? '',
        price: (r['price'] as num? ?? 0).toDouble(),
        type: ListingType.values.asNameMap()[r['type']] ?? ListingType.venta,
        kind: _kindFromDb(r['kind'] as String?),
        bedrooms: r['bedrooms'] as int? ?? 0,
        bathrooms: (r['bathrooms'] as num? ?? 0).toDouble(),
        areaM2: (r['area_m2'] as num? ?? 0).toDouble(),
        photos: (r['photos'] as List? ?? []).cast<String>(),
        amenities: (r['amenities'] as List? ?? []).cast<String>(),
        description: r['description'] as String? ?? '',
        featured: r['featured'] as bool? ?? false,
        status: PropertyStatus.values.asNameMap()[r['status']] ??
            PropertyStatus.pendiente,
        ownerEmail: r['owner_email'] as String?,
        videoUrl: r['video_url'] as String?,
        panorama360Urls:
            (r['panorama360_urls'] as List? ?? []).cast<String>(),
        externalTourUrl: r['external_tour_url'] as String?,
        adminFeedback: r['admin_feedback'] as String?,
        publisherName: r['publisher_name'] as String? ?? 'Bunkerdwell',
        publisherType: _accountTypeFromDb(r['publisher_type'] as String?),
        publisherVerified: r['publisher_verified'] as bool? ?? false,
      );

  Appointment _appointmentFromRow(Map<String, dynamic> r) => Appointment(
        id: r['id'] as String,
        propertyId: r['property_id'] as String? ?? '',
        propertyTitle: r['property_title'] as String? ?? '',
        dateTime: DateTime.parse(r['date_time'] as String).toLocal(),
        userEmail: r['user_email'] as String? ?? '',
        mode: r['mode'] == 'zoom'
            ? AppointmentMode.virtualZoom
            : AppointmentMode.presencial,
        propertyAddress: r['property_address'] as String? ?? '',
        zoomLink: r['zoom_link'] as String?,
        confirmationEmailSent:
            r['confirmation_email_sent'] as bool? ?? false,
      );

  ValuationRequest _valuationFromRow(Map<String, dynamic> r) =>
      ValuationRequest(
        id: r['id'] as String,
        address: r['address'] as String? ?? '',
        city: r['city'] as String? ?? '',
        areaM2: (r['area_m2'] as num? ?? 0).toDouble(),
        userEmail: r['user_email'] as String? ?? '',
        createdAt: DateTime.parse(r['created_at'] as String).toLocal(),
      );
}
