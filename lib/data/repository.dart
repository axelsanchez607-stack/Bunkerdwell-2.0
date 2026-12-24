import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../config.dart';
import '../models/models.dart';

/// Capa de datos de Bunkerdwell.
///
/// Dos implementaciones de esta misma interfaz (la UI no cambia):
///  - [LocalRepository]: datos en el celular (shared_preferences).
///    Es el modo actual mientras no se peguen las credenciales.
///  - SupabaseRepository (lib/data/supabase_repository.dart): backend
///    real — cuentas, base de datos compartida y reglas en servidor
///    (supabase/schema.sql: solo Axel, axelsanchez607@gmail.com, es
///    admin, verifica cuentas y aprueba publicaciones; tipo de cuenta
///    inmutable; sin verificar, RLS impide publicar).
/// main.dart elige automáticamente según lib/config.dart.
abstract class BunkerdwellRepository extends ChangeNotifier {
  /// true si la app está conectada al backend Supabase real.
  bool get backendEnabled;

  /// Registro con correo + contraseña. Devuelve null si todo bien, o
  /// un mensaje para mostrar (p. ej. "revisa tu correo para confirmar").
  Future<String?> signUpWithPassword(UserProfile profile, String password);

  /// Inicio de sesión con correo + contraseña. Null si todo bien.
  Future<String?> signInWithPassword(String email, String password);

  /// Inicio con Google o Apple vía Supabase OAuth ('google' | 'apple').
  /// Null si se lanzó bien; la sesión llega por deep link.
  Future<String?> signInWithOAuth(String provider);
  Future<void> load();
  List<Property> get properties; // solo publicadas (aprobadas)
  List<Property> get allProperties; // todas, para el Panel Admin
  List<Property> get pendingProperties;
  List<Property> get myProperties; // publicaciones del usuario actual
  UserProfile? get user;
  List<UserProfile> get registeredUsers;
  Set<String> get favorites;
  List<Appointment> get appointments;
  List<ValuationRequest> get valuations;
  Future<void> saveUser(UserProfile user);
  Future<void> signOut();
  Future<void> toggleFavorite(String propertyId);
  Future<void> addAppointment(Appointment a);
  Future<void> cancelAppointment(String id);
  Future<void> publishProperty(Property p);
  Future<void> setPropertyStatus(String id, PropertyStatus s, {String? feedback});
  Future<void> updateProperty(Property p); // editar y reenviar a revisión
  /// Axel (admin) crea/edita cualquier publicación: se guarda tal cual,
  /// sin pasar por aprobación (nueva = publicada al instante).
  Future<void> adminSaveProperty(Property p);
  Future<void> deleteProperty(String id);
  Future<void> addValuation(ValuationRequest v);
  /// Axel verifica (o quita la verificación a) una cuenta publicadora.
  Future<void> setUserVerified(String email, bool verified);
  /// Si ya se mostró la pantalla de bienvenida (primera vez sin sesión).
  bool get welcomeSeen;
  Future<void> markWelcomeSeen();
  /// Enlace de Calendly vigente (el que Axel guardó en el Panel o,
  /// si no ha guardado ninguno, [defaultCalendlyUrl]).
  String get calendlyUrl;
  Future<void> setCalendlyUrl(String url);
}

const _img = 'https://images.unsplash.com/';
String _u(String id) => '$_img$id?auto=format&fit=crop&w=1400&q=80';

/// EJEMPLOS de recorrido virtual: reemplazar por material real grabado
/// con celular (video vertical 30-60 s) y fotos 360 de cada propiedad.
/// Video de ejemplo: MP4 público de interiores (Pexels CDN).
/// Panoramas de ejemplo: imágenes equirectangulares de Wikimedia Commons.
const _exampleVideo =
    'https://videos.pexels.com/video-files/3773486/3773486-hd_1920_1080_30fps.mp4';
const _examplePanos = [
  'https://upload.wikimedia.org/wikipedia/commons/thumb/8/87/Panorama_of_the_interior_of_the_United_States_Capitol_rotunda.jpg/2048px-Panorama_of_the_interior_of_the_United_States_Capitol_rotunda.jpg',
  'https://upload.wikimedia.org/wikipedia/commons/thumb/c/c3/360_degree_panorama_of_the_Grand_Canyon.jpg/2048px-360_degree_panorama_of_the_Grand_Canyon.jpg',
];

/// Las 4 propiedades reales de bunkerdwell.com (precios de ejemplo,
/// ajustar con los precios oficiales antes de publicar).
List<Property> seedProperties() => [
      Property(
        id: 'sabino-park',
        title: 'Departamento Moderno a Estrenar',
        city: 'Ciudad de México',
        neighborhood: 'Ampliación del Gas, Azcapotzalco',
        address: 'Calle Sabino · Sabino Park',
        price: 2850000, // precio de ejemplo
        type: ListingType.venta,
        bedrooms: 2, bathrooms: 1, areaM2: 74, featured: true,
        photos: [_u('photo-1522708323590-d24dbb6b0267'), _u('photo-1560448204-e02f11c3d0e2')],
        amenities: ['A estrenar', 'Cocina integral', 'Vigilancia', 'Roof común'],
        description: 'Departamento moderno a estrenar en Sabino Park, Azcapotzalco.',
        videoUrl: _exampleVideo, // EJEMPLO
        panorama360Urls: _examplePanos, // EJEMPLO
        publisherName: 'Bunkerdwell',
        publisherType: AccountType.inmobiliaria,
        publisherVerified: true,
      ),
      Property(
        id: 'armonik-consulado',
        title: 'Departamento a Estrenar · Armonik Residencial',
        city: 'Ciudad de México',
        neighborhood: 'Guadalupe Tepeyac, Gustavo A. Madero',
        address: 'Av. Río Consulado 1787',
        price: 2350000, // precio de ejemplo
        type: ListingType.venta,
        bedrooms: 2, bathrooms: 1, areaM2: 55, featured: true,
        photos: [_u('photo-1502672260266-1c1ef2d93688'), _u('photo-1493809842364-78817add7ffb')],
        amenities: ['A estrenar', 'Gimnasio', 'Salón de usos múltiples'],
        description: 'Departamento a estrenar en Armonik Residencial, sobre Río Consulado.',
        videoUrl: _exampleVideo, // EJEMPLO
        panorama360Urls: _examplePanos, // EJEMPLO
        publisherName: 'Bunkerdwell',
        publisherType: AccountType.inmobiliaria,
        publisherVerified: true,
      ),
      Property(
        id: 'rio-nazas',
        title: 'Amplio Departamento con Roof Garden Privado',
        city: 'Ciudad de México',
        neighborhood: 'Cuauhtémoc',
        address: 'Río Nazas',
        price: 5900000, // precio de ejemplo
        type: ListingType.venta,
        bedrooms: 2, bathrooms: 2.5, areaM2: 130, featured: true,
        photos: [_u('photo-1567767292278-a4f21aa2d36e'), _u('photo-1600607687939-ce8a6c25118c')],
        amenities: ['Roof garden privado', '2.5 baños', 'Amplio'],
        description: 'Amplio departamento con roof garden privado en la Cuauhtémoc.',
        videoUrl: _exampleVideo, // EJEMPLO
        panorama360Urls: _examplePanos, // EJEMPLO
        publisherName: 'Bunkerdwell',
        publisherType: AccountType.inmobiliaria,
        publisherVerified: true,
      ),
      Property(
        id: 'tepeji-43',
        title: 'Exclusivo Townhouse en Condominio Horizontal',
        city: 'Ciudad de México',
        neighborhood: 'Roma Sur, Cuauhtémoc',
        address: 'Tepeji 43',
        price: 9800000, // precio de ejemplo
        type: ListingType.venta, kind: PropertyKind.casa,
        bedrooms: 3, bathrooms: 2, areaM2: 204, featured: true,
        photos: [_u('photo-1600596542815-ffad4c1539a9'), _u('photo-1600585154340-be6161a56a0c')],
        amenities: ['Townhouse', 'Condominio horizontal', 'Roma Sur'],
        description: 'Exclusivo townhouse en condominio horizontal en Roma Sur.',
        videoUrl: _exampleVideo, // EJEMPLO
        panorama360Urls: _examplePanos, // EJEMPLO
        publisherName: 'Bunkerdwell',
        publisherType: AccountType.inmobiliaria,
        publisherVerified: true,
      ),
    ];

class LocalRepository extends BunkerdwellRepository {
  @override
  bool get backendEnabled => false;

  @override
  Future<String?> signUpWithPassword(
      UserProfile profile, String password) async {
    await saveUser(profile);
    return null;
  }

  @override
  Future<String?> signInWithPassword(String email, String password) async {
    final found =
        _users.where((u) => u.email.toLowerCase() == email.trim().toLowerCase());
    if (found.isEmpty) {
      return 'No encontramos esa cuenta en este dispositivo. '
          'Crea tu cuenta o revisa el correo.';
    }
    _user = found.first;
    await _persist();
    return null;
  }

  @override
  Future<String?> signInWithOAuth(String provider) async =>
      'Inicio con $provider: se activa al conectar el backend Supabase. '
      'Por ahora entra con tu correo.';
  List<Property> _userProperties = [];
  UserProfile? _user;
  List<UserProfile> _users = [];
  Set<String> _favorites = {};
  List<Appointment> _appointments = [];
  List<ValuationRequest> _valuations = [];
  bool _welcomeSeen = false;
  String _calendlyUrl = defaultCalendlyUrl;

  @override
  List<Property> get allProperties => List.unmodifiable(_userProperties);
  @override
  List<Property> get properties =>
      _userProperties.where((p) => p.status == PropertyStatus.aprobada).toList();
  @override
  List<Property> get pendingProperties =>
      _userProperties.where((p) => p.status == PropertyStatus.pendiente).toList();
  @override
  List<Property> get myProperties => _user == null
      ? []
      : _userProperties.where((p) => p.ownerEmail == _user!.email).toList();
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
    List<T> decode<T>(String key, T Function(Map<String, dynamic>) f) {
      final raw = prefs.getString(key);
      if (raw == null) return [];
      return (jsonDecode(raw) as List)
          .map((e) => f(e as Map<String, dynamic>))
          .toList();
    }

    // Migración: las 4 propiedades semilla pasan a datos editables para
    // que Axel pueda editarlas/despublicarlas/eliminarlas desde el Panel
    // sin tocar código. Se hace una sola vez (clave all_properties_v2).
    if (prefs.getString('all_properties_v2') != null) {
      _userProperties = decode('all_properties_v2', Property.fromJson);
    } else {
      final legacy = decode('user_properties', Property.fromJson);
      final legacyIds = legacy.map((p) => p.id).toSet();
      _userProperties = [
        ...seedProperties().where((p) => !legacyIds.contains(p.id)),
        ...legacy,
      ];
    }
    _users = decode('users', UserProfile.fromJson);
    _appointments = decode('appointments', Appointment.fromJson);
    _valuations = decode('valuations', ValuationRequest.fromJson);
    _favorites = (prefs.getStringList('favorites') ?? []).toSet();
    _welcomeSeen = prefs.getBool('welcome_seen') ?? false;
    final savedCalendly = prefs.getString('calendly_url');
    if (savedCalendly != null && savedCalendly.trim().isNotEmpty) {
      _calendlyUrl = savedCalendly.trim();
    }
    final u = prefs.getString('current_user');
    if (u != null) _user = UserProfile.fromJson(jsonDecode(u));
    notifyListeners();
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    final encoded =
        jsonEncode(_userProperties.map((e) => e.toJson()).toList());
    await prefs.setString('all_properties_v2', encoded);
    await prefs.setString('user_properties', encoded);
    await prefs.setString(
        'users', jsonEncode(_users.map((e) => e.toJson()).toList()));
    await prefs.setString('appointments',
        jsonEncode(_appointments.map((e) => e.toJson()).toList()));
    await prefs.setString(
        'valuations', jsonEncode(_valuations.map((e) => e.toJson()).toList()));
    await prefs.setStringList('favorites', _favorites.toList());
    await prefs.setBool('welcome_seen', _welcomeSeen);
    await prefs.setString('calendly_url', _calendlyUrl);
    if (_user != null) {
      await prefs.setString('current_user', jsonEncode(_user!.toJson()));
    } else {
      await prefs.remove('current_user');
    }
    notifyListeners();
  }

  @override
  Future<void> saveUser(UserProfile user) async {
    _user = user;
    _users.removeWhere((u) => u.email == user.email);
    _users.add(user);
    await _persist();
  }

  @override
  Future<void> markWelcomeSeen() async {
    _welcomeSeen = true;
    await _persist();
  }

  @override
  Future<void> setCalendlyUrl(String url) async {
    final clean = url.trim();
    _calendlyUrl = clean.isEmpty ? defaultCalendlyUrl : clean;
    await _persist();
  }

  @override
  Future<void> signOut() async {
    _user = null;
    await _persist();
  }

  @override
  Future<void> toggleFavorite(String propertyId) async {
    _favorites.contains(propertyId)
        ? _favorites.remove(propertyId)
        : _favorites.add(propertyId);
    await _persist();
  }

  @override
  Future<void> addAppointment(Appointment a) async {
    _appointments.add(a);
    await _persist();
  }

  @override
  Future<void> cancelAppointment(String id) async {
    _appointments.removeWhere((a) => a.id == id);
    await _persist();
  }

  @override
  Future<void> publishProperty(Property p) async {
    _userProperties.removeWhere((e) => e.id == p.id);
    _userProperties.add(p);
    await _persist();
  }

  @override
  Future<void> adminSaveProperty(Property p) async {
    final i = _userProperties.indexWhere((e) => e.id == p.id);
    if (i >= 0) {
      _userProperties[i] = p;
    } else {
      _userProperties.insert(0, p);
    }
    await _persist();
  }

  @override
  Future<void> deleteProperty(String id) async {
    _userProperties.removeWhere((p) => p.id == id);
    _favorites.remove(id);
    await _persist();
  }

  @override
  Future<void> setPropertyStatus(String id, PropertyStatus s,
      {String? feedback}) async {
    _userProperties = _userProperties
        .map((p) => p.id == id
            ? p.copyWith(
                status: s,
                adminFeedback: feedback,
                clearFeedback: s == PropertyStatus.aprobada)
            : p)
        .toList();
    await _persist();
  }

  @override
  Future<void> updateProperty(Property p) async {
    // Editar una publicación la regresa a revisión (pendiente, sin feedback).
    final updated =
        p.copyWith(status: PropertyStatus.pendiente, clearFeedback: true);
    if (_userProperties.any((e) => e.id == p.id)) {
      _userProperties =
          _userProperties.map((e) => e.id == p.id ? updated : e).toList();
    } else {
      _userProperties.add(updated);
    }
    await _persist();
  }

  @override
  Future<void> setUserVerified(String email, bool verified) async {
    _users = _users
        .map((u) => u.email == email ? u.copyWith(verified: verified) : u)
        .toList();
    if (_user?.email == email) {
      _user = _user!.copyWith(verified: verified);
    }
    // La insignia de sus publicaciones sigue el estado de la cuenta.
    _userProperties = _userProperties
        .map((p) => p.ownerEmail == email
            ? p.copyWith(publisherVerified: verified)
            : p)
        .toList();
    await _persist();
  }

  @override
  Future<void> addValuation(ValuationRequest v) async {
    _valuations.add(v);
    await _persist();
  }
}
