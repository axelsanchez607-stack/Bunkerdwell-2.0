enum ListingType { venta, renta }

/// Tipos de inmueble que maneja Bunkerdwell: el fuerte son las casas de
/// lujo en buenas zonas, pero también departamentos, locales comerciales
/// de lujo, terrenos, oficinas y bodegas.
enum PropertyKind { casa, departamento, localComercial, terreno, oficina, bodega }

extension PropertyKindLabel on PropertyKind {
  String get label => switch (this) {
        PropertyKind.casa => 'Casa',
        PropertyKind.departamento => 'Departamento',
        PropertyKind.localComercial => 'Local comercial',
        PropertyKind.terreno => 'Terreno',
        PropertyKind.oficina => 'Oficina',
        PropertyKind.bodega => 'Bodega',
      };
}

/// Amenidades seleccionables según el tipo de inmueble (chips en el
/// formulario de Publicar). Los detalles finos van en la descripción.
List<String> amenitiesForKind(PropertyKind kind) => switch (kind) {
      PropertyKind.casa => const [
          'Jardín', 'Alberca', 'Roof garden', 'Terraza', 'Cuarto de servicio',
          'Seguridad 24 h', 'Cocina integral', 'Estudio', 'Family room',
          'Bodega', 'Estacionamiento techado', 'Paneles solares',
          'Chimenea', 'Vestidor', 'Cuarto de lavado',
        ],
      PropertyKind.departamento => const [
          'Roof garden', 'Gimnasio', 'Alberca', 'Salón de usos múltiples',
          'Seguridad 24 h', 'Elevador', 'Balcón', 'Cocina integral',
          'Bodega', 'Estacionamiento', 'Área infantil', 'Business center',
          'Pet friendly', 'Cuarto de lavado', 'Vestidor',
        ],
      PropertyKind.localComercial => const [
          'Frente comercial', 'Bodega', 'Estacionamiento para clientes',
          'Doble altura', 'Mezanine', 'Aire acondicionado', 'Baños',
          'Cortina metálica', 'Uso de suelo comercial', 'Esquina',
          'Trampa de grasa', 'Andén de carga',
        ],
      PropertyKind.terreno => const [
          'Uso de suelo habitacional', 'Uso de suelo comercial',
          'Servicios a pie de lote', 'Escriturado', 'Plano / topografía',
          'Esquina', 'Frente amplio', 'Bardeado', 'Libre de gravamen',
          'En fraccionamiento', 'Vista panorámica',
        ],
      PropertyKind.oficina => const [
          'Sala de juntas', 'Recepción', 'Aire acondicionado central',
          'Elevador', 'Seguridad 24 h', 'Estacionamiento', 'Bodega',
          'Cocineta', 'Baños privados', 'Acceso controlado',
          'Amueblada', 'Terraza',
        ],
      PropertyKind.bodega => const [
          'Andén de carga', 'Doble altura', 'Patio de maniobras',
          'Oficinas', 'Seguridad 24 h', 'Estacionamiento', 'Rampa',
          'Uso de suelo industrial', 'Baños', 'Mezanine',
          'Acceso a tráiler',
        ],
    };

enum PropertyStatus { aprobada, pendiente, rechazada, despublicada }

extension PropertyStatusLabel on PropertyStatus {
  String get label => switch (this) {
        PropertyStatus.aprobada => 'Publicada',
        PropertyStatus.pendiente => 'En revisión',
        PropertyStatus.rechazada => 'Rechazada',
        PropertyStatus.despublicada => 'Despublicada',
      };
}

/// Rol legacy (solo para leer JSON guardado antes del modelo LuxuryEstate).
enum UserRole { comprador, vendedor, ambos }

/// Modelo tipo LuxuryEstate: quienes publican en el marketplace son
/// inmobiliarias y vendedores independientes; Axel (admin) es el jefe de
/// todo y verifica cuentas y aprueba publicaciones. El comprador explora,
/// guarda favoritos y agenda citas. "Comprar y vender" es un vendedor
/// independiente que además busca comprar.
enum AccountType { inmobiliaria, vendedorIndependiente, comprador, comprarYVender }

extension AccountTypeInfo on AccountType {
  String get label => switch (this) {
        AccountType.inmobiliaria => 'Inmobiliaria',
        AccountType.vendedorIndependiente => 'Vendedor independiente',
        AccountType.comprador => 'Comprador',
        AccountType.comprarYVender => 'Comprar y vender',
      };

  String get description => switch (this) {
        AccountType.inmobiliaria =>
          'Agencia o empresa inmobiliaria que publica su cartera de inmuebles de lujo.',
        AccountType.vendedorIndependiente =>
          'Asesor o dueño que publica inmuebles por su cuenta.',
        AccountType.comprador =>
          'Buscas tu próximo inmueble: explora, guarda favoritos y agenda citas.',
        AccountType.comprarYVender =>
          'Publicas inmuebles como vendedor independiente y además buscas comprar.',
      };

  /// Solo publican inmobiliarias y vendedores independientes
  /// (incluido quien compra y vende). El comprador no publica.
  bool get canPublish => this != AccountType.comprador;

  /// Las cuentas que publican requieren verificación de Axel antes de
  /// poder publicar.
  bool get needsVerification => canPublish;

  /// Cómo se muestra en la ficha como tipo de publicador.
  String get publisherLabel => switch (this) {
        AccountType.inmobiliaria => 'Inmobiliaria',
        _ => 'Vendedor independiente',
      };
}

class Property {
  final String id;
  final String title;
  final String city;
  final String neighborhood;
  final String address;
  final double price; // MXN
  final ListingType type;
  final PropertyKind kind;
  final int bedrooms;
  final double bathrooms;
  final double areaM2;
  final List<String> photos;
  final List<String> amenities;
  final String description;
  final bool featured;
  final PropertyStatus status;
  final String? ownerEmail;
  final String? videoUrl; // video rápido de recorrido (MP4 vertical)
  final List<String> panorama360Urls; // fotos equirectangulares 360 por cuarto
  final String? externalTourUrl; // enlace a la página de recorridos de bunkerdwell.com
  final String? adminFeedback; // motivo/feedback de Axel al rechazar
  final String publisherName; // quién publica (inmobiliaria o vendedor)
  final AccountType publisherType;
  final bool publisherVerified; // insignia Verificado en la ficha
  bool get hasVirtualTour =>
      (videoUrl != null && videoUrl!.isNotEmpty) || panorama360Urls.isNotEmpty;

  const Property({
    required this.id,
    required this.title,
    required this.city,
    required this.neighborhood,
    required this.address,
    required this.price,
    required this.type,
    this.kind = PropertyKind.departamento,
    required this.bedrooms,
    required this.bathrooms,
    required this.areaM2,
    required this.photos,
    this.amenities = const [],
    this.description = '',
    this.featured = false,
    this.status = PropertyStatus.aprobada,
    this.ownerEmail,
    this.videoUrl,
    this.panorama360Urls = const [],
    this.externalTourUrl,
    this.adminFeedback,
    this.publisherName = 'Bunkerdwell',
    this.publisherType = AccountType.inmobiliaria,
    this.publisherVerified = false,
  });

  Property copyWith({
    PropertyStatus? status,
    String? adminFeedback,
    bool clearFeedback = false,
    String? title,
    String? city,
    String? neighborhood,
    String? address,
    double? price,
    ListingType? type,
    PropertyKind? kind,
    int? bedrooms,
    double? bathrooms,
    double? areaM2,
    List<String>? photos,
    String? description,
    String? videoUrl,
    List<String>? panorama360Urls,
    String? externalTourUrl,
    String? publisherName,
    AccountType? publisherType,
    bool? publisherVerified,
  }) =>
      Property(
        id: id, title: title ?? this.title, city: city ?? this.city,
        neighborhood: neighborhood ?? this.neighborhood,
        address: address ?? this.address, price: price ?? this.price,
        type: type ?? this.type, kind: kind ?? this.kind,
        bedrooms: bedrooms ?? this.bedrooms,
        bathrooms: bathrooms ?? this.bathrooms, areaM2: areaM2 ?? this.areaM2,
        photos: photos ?? this.photos, amenities: amenities,
        description: description ?? this.description, featured: featured,
        status: status ?? this.status, ownerEmail: ownerEmail,
        videoUrl: videoUrl ?? this.videoUrl,
        panorama360Urls: panorama360Urls ?? this.panorama360Urls,
        externalTourUrl: externalTourUrl ?? this.externalTourUrl,
        adminFeedback: clearFeedback ? null : (adminFeedback ?? this.adminFeedback),
        publisherName: publisherName ?? this.publisherName,
        publisherType: publisherType ?? this.publisherType,
        publisherVerified: publisherVerified ?? this.publisherVerified,
      );

  Map<String, dynamic> toJson() => {
        'id': id, 'title': title, 'city': city, 'neighborhood': neighborhood,
        'address': address, 'price': price, 'type': type.name,
        'bedrooms': bedrooms, 'bathrooms': bathrooms, 'areaM2': areaM2,
        'photos': photos, 'amenities': amenities, 'description': description,
        'featured': featured, 'status': status.name, 'ownerEmail': ownerEmail,
        'videoUrl': videoUrl, 'panorama360Urls': panorama360Urls,
        'kind': kind.name, 'externalTourUrl': externalTourUrl,
        'adminFeedback': adminFeedback,
        'publisherName': publisherName,
        'publisherType': publisherType.name,
        'publisherVerified': publisherVerified,
      };

  factory Property.fromJson(Map<String, dynamic> j) => Property(
        id: j['id'] as String,
        title: j['title'] as String,
        city: j['city'] as String? ?? 'Ciudad de México',
        neighborhood: j['neighborhood'] as String? ?? '',
        address: j['address'] as String? ?? '',
        price: (j['price'] as num).toDouble(),
        type: ListingType.values.byName(j['type'] as String? ?? 'venta'),
        bedrooms: j['bedrooms'] as int? ?? 0,
        bathrooms: (j['bathrooms'] as num? ?? 0).toDouble(),
        areaM2: (j['areaM2'] as num? ?? 0).toDouble(),
        photos: (j['photos'] as List? ?? []).cast<String>(),
        amenities: (j['amenities'] as List? ?? []).cast<String>(),
        description: j['description'] as String? ?? '',
        featured: j['featured'] as bool? ?? false,
        status: PropertyStatus.values.asNameMap()[j['status']] ??
            PropertyStatus.aprobada,
        ownerEmail: j['ownerEmail'] as String?,
        videoUrl: j['videoUrl'] as String?,
        panorama360Urls:
            (j['panorama360Urls'] as List? ?? []).cast<String>(),
        kind: PropertyKind.values.asNameMap()[j['kind']] ??
            PropertyKind.departamento,
        externalTourUrl: j['externalTourUrl'] as String?,
        adminFeedback: j['adminFeedback'] as String?,
        publisherName: j['publisherName'] as String? ?? 'Bunkerdwell',
        publisherType:
            AccountType.values.asNameMap()[j['publisherType']] ??
                AccountType.inmobiliaria,
        publisherVerified: j['publisherVerified'] as bool? ?? false,
      );
}

class UserProfile {
  final String name;
  final String email;
  final String phone;
  final AccountType accountType;
  final bool verified; // verificado por Axel en el Panel (cuentas que publican)
  const UserProfile({
    required this.name,
    required this.email,
    this.phone = '',
    this.accountType = AccountType.comprador,
    this.verified = false,
  });

  bool get isAdmin => email.toLowerCase() == 'axelsanchez607@gmail.com';

  /// El admin no necesita verificación; los demás publicadores sí.
  bool get isVerified => isAdmin || verified;

  /// Puede abrir el formulario de Vender: tipo publicador + verificado.
  bool get canPublish => accountType.canPublish && isVerified;

  UserProfile copyWith({
    String? name,
    String? phone,
    AccountType? accountType,
    bool? verified,
  }) =>
      UserProfile(
        name: name ?? this.name,
        email: email,
        phone: phone ?? this.phone,
        accountType: accountType ?? this.accountType,
        verified: verified ?? this.verified,
      );

  Map<String, dynamic> toJson() => {
        'name': name,
        'email': email,
        'phone': phone,
        'accountType': accountType.name,
        'verified': verified,
        // Compatibilidad con versiones anteriores:
        'role': switch (accountType) {
          AccountType.comprador => 'comprador',
          AccountType.comprarYVender => 'ambos',
          _ => 'vendedor',
        },
      };

  factory UserProfile.fromJson(Map<String, dynamic> j) => UserProfile(
        name: j['name'] as String? ?? '',
        email: j['email'] as String? ?? '',
        phone: j['phone'] as String? ?? '',
        // JSON viejo sin accountType: se mapea desde el rol anterior.
        accountType: AccountType.values.asNameMap()[j['accountType']] ??
            switch (j['role'] as String?) {
              'vendedor' => AccountType.vendedorIndependiente,
              'ambos' => AccountType.comprarYVender,
              _ => AccountType.comprador,
            },
        verified: j['verified'] as bool? ?? false,
      );
}

/// Modalidad de la cita: virtual por Zoom o presencial en el inmueble.
enum AppointmentMode { virtualZoom, presencial }

extension AppointmentModeLabel on AppointmentMode {
  String get label => switch (this) {
        AppointmentMode.virtualZoom => 'Virtual por Zoom',
        AppointmentMode.presencial => 'Presencial',
      };
}

class Appointment {
  final String id;
  final String propertyId;
  final String propertyTitle;
  final DateTime dateTime;
  final String userEmail;
  final AppointmentMode mode;
  final String propertyAddress;

  /// Enlace Zoom de la cita virtual. TODO(backend): se genera con la
  /// Zoom API al conectar el backend y se envía en el correo de
  /// confirmación; hoy queda null y la app avisa que llegará por correo.
  final String? zoomLink;

  /// Si ya se envió el correo de confirmación. TODO(backend): lo marca
  /// el servicio de correo transaccional (Resend/SendGrid).
  final bool confirmationEmailSent;
  const Appointment({
    required this.id,
    required this.propertyId,
    required this.propertyTitle,
    required this.dateTime,
    required this.userEmail,
    this.mode = AppointmentMode.presencial,
    this.propertyAddress = '',
    this.zoomLink,
    this.confirmationEmailSent = false,
  });
  bool get isVirtual => mode == AppointmentMode.virtualZoom;
  Map<String, dynamic> toJson() => {
        'id': id, 'propertyId': propertyId, 'propertyTitle': propertyTitle,
        'dateTime': dateTime.toIso8601String(), 'userEmail': userEmail,
        'mode': mode.name, 'propertyAddress': propertyAddress,
        'zoomLink': zoomLink,
        'confirmationEmailSent': confirmationEmailSent,
      };
  factory Appointment.fromJson(Map<String, dynamic> j) => Appointment(
        id: j['id'] as String,
        propertyId: j['propertyId'] as String,
        propertyTitle: j['propertyTitle'] as String? ?? '',
        dateTime: DateTime.parse(j['dateTime'] as String),
        userEmail: j['userEmail'] as String? ?? '',
        // Citas guardadas antes de la modalidad: presenciales.
        mode: AppointmentMode.values.asNameMap()[j['mode']] ??
            AppointmentMode.presencial,
        propertyAddress: j['propertyAddress'] as String? ?? '',
        zoomLink: j['zoomLink'] as String?,
        confirmationEmailSent: j['confirmationEmailSent'] as bool? ?? false,
      );
}

class ValuationRequest {
  final String id;
  final String address;
  final String city;
  final double areaM2;
  final String userEmail;
  final DateTime createdAt;
  const ValuationRequest({
    required this.id,
    required this.address,
    required this.city,
    required this.areaM2,
    required this.userEmail,
    required this.createdAt,
  });
  Map<String, dynamic> toJson() => {
        'id': id, 'address': address, 'city': city, 'areaM2': areaM2,
        'userEmail': userEmail, 'createdAt': createdAt.toIso8601String(),
      };
  factory ValuationRequest.fromJson(Map<String, dynamic> j) => ValuationRequest(
        id: j['id'] as String,
        address: j['address'] as String? ?? '',
        city: j['city'] as String? ?? '',
        areaM2: (j['areaM2'] as num? ?? 0).toDouble(),
        userEmail: j['userEmail'] as String? ?? '',
        createdAt: DateTime.parse(j['createdAt'] as String),
      );
}
