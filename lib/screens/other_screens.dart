import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../config.dart';
import '../data/repository.dart';
import '../models/models.dart';
import '../theme.dart';
import 'package:url_launcher/url_launcher.dart';
import '../widgets/bunker_logo.dart';
import '../widgets/premium.dart';
import '../widgets/property_card.dart';
import 'auth_gate.dart';
import 'detail_screen.dart';

/// El tipo de cuenta se elige al registrarse y ya no se puede cambiar
/// en la app. Para solicitar un cambio, el usuario escribe a
/// bunkerdwell@gmail.com y Axel lo revisa.
Future<void> requestAccountTypeChange(UserProfile user) async {
  final uri = Uri(
    scheme: 'mailto',
    path: 'bunkerdwell@gmail.com',
    queryParameters: {
      'subject': 'Solicitud de cambio de tipo de cuenta',
      'body': 'Hola Bunkerdwell,\n\n'
          'Soy ${user.name} (${user.email}) y mi cuenta actual es '
          '${user.accountType.label}. Quiero solicitar un cambio de '
          'tipo de cuenta.\n\nGracias.',
    },
  );
  await launchUrl(uri, mode: LaunchMode.externalApplication);
}

class FavoritesScreen extends StatelessWidget {
  final BunkerdwellRepository repo;
  const FavoritesScreen({super.key, required this.repo});
  @override
  Widget build(BuildContext context) {
    final favs =
        repo.properties.where((p) => repo.favorites.contains(p.id)).toList();
    if (favs.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text(
                'Aún no tienes favoritos.\nExplora libremente y toca el corazón en una propiedad para guardarla.',
                textAlign: TextAlign.center),
            if (repo.user == null) ...[
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () => ensureAccount(context, repo,
                    reason:
                        'Crea tu cuenta para guardar tus inmuebles favoritos.'),
                child: const Text('CREAR CUENTA'),
              ),
            ],
          ]),
        ),
      );
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Favoritos', style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 12),
        for (final p in favs)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: PropertyCard(
              property: p,
              isFavorite: true,
              onFavorite: () => repo.toggleFavorite(p.id),
              onTap: () => Navigator.push(context,
                  PremiumPageRoute(builder: (_) => DetailScreen(repo: repo, property: p))),
            ),
          ),
      ],
    );
  }
}

class AppointmentsScreen extends StatelessWidget {
  final BunkerdwellRepository repo;
  const AppointmentsScreen({super.key, required this.repo});
  @override
  Widget build(BuildContext context) {
    final items = [...repo.appointments]
      ..sort((a, b) => a.dateTime.compareTo(b.dateTime));
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Mis citas', style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 12),
        if (items.isEmpty)
          const Text('No tienes citas. Agenda una desde el detalle de una propiedad.'),
        if (items.isEmpty && repo.user == null) ...[
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: () => ensureAccount(context, repo,
                reason: 'Crea tu cuenta para agendar y ver tus citas.'),
            child: const Text('CREAR CUENTA'),
          ),
        ],
        for (final a in items)
          Card(
            color: Colors.white,
            child: ListTile(
              leading: Icon(
                  a.isVirtual
                      ? Icons.videocam_outlined
                      : Icons.calendar_month,
                  color: BunkerColors.gold),
              title: Text(a.propertyTitle),
              subtitle: Text(
                  '${DateFormat("EEEE d 'de' MMMM, HH:mm", 'es_MX').format(a.dateTime)}\n'
                  '${a.isVirtual ? 'Virtual por Zoom · el enlace te llegará por correo' : 'Presencial · ${a.propertyAddress}'}'),
              isThreeLine: true,
              trailing: IconButton(
                icon: const Icon(Icons.delete_outline),
                onPressed: () => repo.cancelAppointment(a.id),
              ),
            ),
          ),
      ],
    );
  }
}

class SellScreen extends StatefulWidget {
  final BunkerdwellRepository repo;
  final Property? editing; // publicación que se edita (vendedor o admin)
  /// Modo admin (Axel): crea/edita cualquier publicación y se guarda al
  /// instante, sin aprobación. Sin editing = propiedad nueva publicada ya.
  final bool adminMode;
  const SellScreen(
      {super.key, required this.repo, this.editing, this.adminMode = false});
  @override
  State<SellScreen> createState() => _SellScreenState();
}

class _SellScreenState extends State<SellScreen> {
  final _form = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _city = TextEditingController(text: 'Ciudad de México');
  final _neighborhood = TextEditingController();
  final _address = TextEditingController();
  final _price = TextEditingController();
  final _bedrooms = TextEditingController(text: '2');
  final _bathrooms = TextEditingController(text: '1');
  final _area = TextEditingController();
  final _photo = TextEditingController(); // URLs separadas por coma
  final _description = TextEditingController();
  final _videoUrl = TextEditingController();
  final _panos = TextEditingController();
  final _externalTour = TextEditingController();
  ListingType _type = ListingType.venta;
  PropertyKind _kind = PropertyKind.casa;
  final Set<String> _selectedAmenities = {};

  @override
  void initState() {
    super.initState();
    final e = widget.editing;
    if (e != null) {
      _title.text = e.title; _city.text = e.city;
      _neighborhood.text = e.neighborhood; _address.text = e.address;
      _price.text = e.price.toStringAsFixed(0);
      _bedrooms.text = '${e.bedrooms}'; _bathrooms.text = '${e.bathrooms}';
      _area.text = e.areaM2.toStringAsFixed(0);
      _photo.text = e.photos.join(', ');
      _selectedAmenities.addAll(e.amenities);
      _description.text = e.description;
      _videoUrl.text = e.videoUrl ?? '';
      _panos.text = e.panorama360Urls.join(', ');
      _externalTour.text = e.externalTourUrl ?? '';
      _type = e.type; _kind = e.kind;
    }
  }

  Future<void> _publish() async {
    if (!_form.currentState!.validate()) return;
    final user = widget.repo.user;
    if (widget.adminMode ? (user == null || !user.isAdmin) : (user == null || !user.canPublish)) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(widget.adminMode
              ? 'Solo Axel (admin) puede crear/editar desde el Panel.'
              : 'Solo inmobiliarias y vendedores independientes verificados pueden publicar.')));
      return;
    }
    final editing = widget.editing;
    final property = Property(
      id: editing?.id ?? 'user-${DateTime.now().millisecondsSinceEpoch}',
      title: _title.text.trim(),
      city: _city.text.trim(),
      neighborhood: _neighborhood.text.trim(),
      address: _address.text.trim(),
      price: double.parse(_price.text.replaceAll(',', '')),
      type: _type,
      kind: _kind,
      bedrooms: int.tryParse(_bedrooms.text) ?? 0,
      bathrooms: double.tryParse(_bathrooms.text) ?? 0,
      areaM2: double.tryParse(_area.text) ?? 0,
      photos: _photo.text.trim().isEmpty
          ? ['https://images.unsplash.com/photo-1560448204-e02f11c3d0e2?auto=format&fit=crop&w=1400&q=80']
          : _photo.text.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList(),
      amenities: _selectedAmenities.toList(),
      featured: editing?.featured ?? widget.adminMode,
      description: _description.text.trim(),
      // TODO(producción): subir archivos a Supabase Storage en vez de URLs.
      videoUrl:
          _videoUrl.text.trim().isEmpty ? null : _videoUrl.text.trim(),
      panorama360Urls: _panos.text
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList(),
      externalTourUrl:
          _externalTour.text.trim().isEmpty ? null : _externalTour.text.trim(),
      // Admin: nueva = publicada al instante; editar conserva el estado.
      // Vendedor: siempre entra a revisión de Axel.
      status: widget.adminMode
          ? (editing?.status ?? PropertyStatus.aprobada)
          : PropertyStatus.pendiente,
      ownerEmail: editing?.ownerEmail ?? user.email,
      publisherName: editing?.publisherName ??
          (widget.adminMode ? 'Bunkerdwell' : user.name),
      publisherType: editing?.publisherType ??
          (widget.adminMode ? AccountType.inmobiliaria : user.accountType),
      publisherVerified:
          editing?.publisherVerified ?? user.isVerified,
    );
    if (widget.adminMode) {
      await widget.repo.adminSaveProperty(property);
    } else if (editing != null) {
      await widget.repo.updateProperty(property);
    } else {
      await widget.repo.publishProperty(property);
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(widget.adminMode
              ? (editing != null
                  ? 'Cambios guardados. La publicación ya se ve actualizada.'
                  : 'Propiedad publicada al instante en el marketplace.')
              : 'Publicación enviada. Bunkerdwell la revisa antes de publicarla; verás el resultado en Mis publicaciones.')));
      if (widget.adminMode) {
        Navigator.pop(context);
      } else {
        _form.currentState!.reset();
      }
    }
  }

  Future<void> _valuation() async {
    final user = widget.repo.user;
    if (user == null || _address.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Inicia sesión y escribe la dirección para valuar.')));
      return;
    }
    await widget.repo.addValuation(ValuationRequest(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      address: _address.text.trim(),
      city: _city.text.trim(),
      areaM2: double.tryParse(_area.text) ?? 0,
      userEmail: user.email,
      createdAt: DateTime.now(),
    ));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Valuación gratuita solicitada.')));
    }
  }

  Widget _field(TextEditingController c, String label,
          {TextInputType? keyboard, bool required = true}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextFormField(
          controller: c,
          keyboardType: keyboard,
          decoration: InputDecoration(labelText: label),
          validator: required
              ? (v) => (v == null || v.trim().isEmpty) ? 'Requerido' : null
              : null,
        ),
      );

  @override
  Widget build(BuildContext context) {
    final user = widget.repo.user;
    // Modelo LuxuryEstate: solo inmobiliarias y vendedores independientes
    // verificados por Axel pueden publicar.
    if (!widget.adminMode && (user == null || !user.canPublish)) {
      return _SellGate(repo: widget.repo, user: user);
    }
    if (widget.adminMode && (user == null || !user.isAdmin)) {
      return const Center(
          child: Padding(
              padding: EdgeInsets.all(24),
              child: Text('Solo Axel (admin) puede usar esta pantalla.')));
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
            widget.adminMode
                ? (widget.editing != null
                    ? 'Editar publicación'
                    : 'Nueva propiedad')
                : (widget.editing != null
                    ? 'Editar publicación'
                    : '¿Tienes un inmueble para vender?'),
            style: Theme.of(context).textTheme.headlineMedium),
        Text(widget.adminMode
            ? 'Modo admin: se guarda al instante, sin aprobación. Pega URLs de fotos, video, fotos 360 o el enlace de tu recorrido virtual.'
            : 'Casas de lujo, departamentos, locales comerciales, terrenos, oficinas y bodegas. Publica tu inmueble; Bunkerdwell lo revisa y lo promueve en el marketplace.'),
        if (!widget.adminMode && widget.editing?.adminFeedback != null) ...[
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: BunkerColors.cream,
              border: Border.all(color: BunkerColors.gold),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text('Feedback de Bunkerdwell: ${widget.editing!.adminFeedback}'),
          ),
        ],
        const SizedBox(height: 16),
        Form(
          key: _form,
          child: Column(children: [
            _field(_title, 'Título de la publicación'),
            Row(children: [
              Expanded(child: _field(_city, 'Ciudad')),
              const SizedBox(width: 10),
              Expanded(child: _field(_neighborhood, 'Colonia / zona')),
            ]),
            _field(_address, 'Dirección'),
            Row(children: [
              Expanded(
                  child: _field(_price, 'Precio MXN',
                      keyboard: TextInputType.number)),
              const SizedBox(width: 10),
              Expanded(
                child: DropdownButtonFormField<ListingType>(
                  value: _type,
                  decoration: const InputDecoration(labelText: 'Venta / renta'),
                  items: const [
                    DropdownMenuItem(value: ListingType.venta, child: Text('Venta')),
                    DropdownMenuItem(value: ListingType.renta, child: Text('Renta')),
                  ],
                  onChanged: (v) => setState(() => _type = v ?? ListingType.venta),
                ),
              ),
            ]),
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: DropdownButtonFormField<PropertyKind>(
                value: _kind,
                decoration: const InputDecoration(labelText: 'Tipo de inmueble'),
                items: [
                  for (final k in PropertyKind.values)
                    DropdownMenuItem(value: k, child: Text(k.label)),
                ],
                onChanged: (v) => setState(() {
                    _kind = v ?? PropertyKind.casa;
                    _selectedAmenities
                        .retainAll(amenitiesForKind(_kind).toSet());
                  }),
              ),
            ),
            Row(children: [
              Expanded(child: _field(_bedrooms, 'Recámaras', keyboard: TextInputType.number)),
              const SizedBox(width: 10),
              Expanded(child: _field(_bathrooms, 'Baños', keyboard: TextInputType.number)),
              const SizedBox(width: 10),
              Expanded(child: _field(_area, 'm²', keyboard: TextInputType.number)),
            ]),
            _field(_photo, 'URLs de fotos (separadas por coma)',
                keyboard: TextInputType.url, required: false),
            Align(
              alignment: Alignment.centerLeft,
              child: Text('Amenidades de ${_kind.label.toLowerCase()}',
                  style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
            const SizedBox(height: 4),
            const Align(
              alignment: Alignment.centerLeft,
              child: Text(
                  'Selecciona las que apliquen. Los detalles finos van '
                  'en la descripción.',
                  style: TextStyle(color: BunkerColors.stone)),
            ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: Wrap(spacing: 8, runSpacing: 8, children: [
                for (final a in amenitiesForKind(_kind))
                  FilterChip(
                    label: Text(a),
                    selected: _selectedAmenities.contains(a),
                    checkmarkColor: BunkerColors.black,
                    onSelected: (sel) => setState(() => sel
                        ? _selectedAmenities.add(a)
                        : _selectedAmenities.remove(a)),
                  ),
                // Amenidades ya guardadas que no están en el catálogo
                // del tipo (p. ej. de una publicación anterior).
                for (final a in _selectedAmenities
                    .where((a) => !amenitiesForKind(_kind).contains(a)))
                  FilterChip(
                    label: Text(a),
                    selected: true,
                    checkmarkColor: BunkerColors.black,
                    onSelected: (_) =>
                        setState(() => _selectedAmenities.remove(a)),
                  ),
              ]),
            ),
            const SizedBox(height: 16),
            _field(_description,
                'Descripción (aquí van los detalles finos)',
                required: false),
            const SizedBox(height: 4),
            Text('Recorrido virtual (opcional)',
                style: Theme.of(context).textTheme.titleLarge),
            const Text(
                'Agrega un video rápido y fotos 360: las propiedades con recorrido se venden más rápido.'),
            const SizedBox(height: 10),
            _field(_videoUrl, 'URL de video MP4 (30-60 s, vertical)',
                keyboard: TextInputType.url, required: false),
            _field(_panos, 'URLs de fotos 360 por cuarto (separadas por coma)',
                keyboard: TextInputType.url, required: false),
            _field(_externalTour,
                'Enlace de recorrido virtual externo (página de recorridos de bunkerdwell.com)',
                keyboard: TextInputType.url, required: false),
          ]),
        ),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
              onPressed: _publish,
              child: Text(widget.adminMode
                  ? (widget.editing != null
                      ? 'GUARDAR CAMBIOS'
                      : 'PUBLICAR AHORA')
                  : (widget.editing != null
                      ? 'REENVIAR A REVISIÓN'
                      : 'PUBLICAR INMUEBLE'))),
        ),
        if (!widget.adminMode) ...[
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
                onPressed: _valuation,
                child: const Text('SOLICITAR VALUACIÓN GRATUITA')),
          ),
        ],
      ],
    );
  }
}


/// Pantalla elegante cuando la cuenta no puede publicar todavía:
/// sin sesión, comprador, o publicador aún sin verificar por Axel.
class _SellGate extends StatelessWidget {
  final BunkerdwellRepository repo;
  final UserProfile? user;
  const _SellGate({required this.repo, required this.user});

  @override
  Widget build(BuildContext context) {
    final u = user;
    final (title, body) = switch (u) {
      null => (
          'Publica con Bunkerdwell',
          'En nuestro marketplace publican inmobiliarias y vendedores '
              'independientes verificados. Crea tu cuenta y elige tu tipo '
              'de cuenta para empezar.'
        ),
      UserProfile(accountType: AccountType.comprador) => (
          'Tu cuenta es de comprador',
          'Como comprador puedes explorar inmuebles de lujo, guardar '
              'favoritos y agendar citas. Para publicar necesitas una '
              'cuenta de inmobiliaria o de vendedor independiente.'
        ),
      _ => (
          'Tu cuenta está en revisión',
          'Bunkerdwell verifica cada inmobiliaria y vendedor independiente '
              'antes de publicar. En cuanto tu cuenta quede verificada '
              'podrás publicar aquí.'
        ),
    };
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const SizedBox(height: 40),
        const Icon(Icons.apartment, size: 56, color: BunkerColors.gold),
        const SizedBox(height: 16),
        Text(title,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 12),
        Text(body, textAlign: TextAlign.center),
        if (u != null) ...[
          const SizedBox(height: 12),
          Center(
            child: Chip(
              label: Text(u.accountType.canPublish
                  ? '${u.accountType.label} · En revisión'
                  : u.accountType.label),
              backgroundColor: BunkerColors.cream,
            ),
          ),
        ],
        const SizedBox(height: 24),
        if (u == null)
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              // Registro en el momento de publicar; al terminar regresa
              // aquí (formulario si ya está verificado, o aviso de revisión).
              onPressed: () => ensureAccount(context, repo,
                  reason:
                      'Para publicar, crea tu cuenta de inmobiliaria o vendedor independiente.',
                  suggestedType: AccountType.vendedorIndependiente),
              child: const Text('CREAR CUENTA'),
            ),
          )
        else if (!u.accountType.canPublish) ...[
          const Text(
            'El tipo de cuenta se elige al registrarte y no se puede '
            'cambiar en la app. Para solicitar un cambio escribe a '
            'bunkerdwell@gmail.com.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () => requestAccountTypeChange(u),
              icon: const Icon(Icons.mail_outline),
              label: const Text('ESCRIBIR A BUNKERDWELL@GMAIL.COM'),
            ),
          ),
        ],
      ],
    );
  }
}

/// Selector de tipo de cuenta con descripción de cada uno.
class AccountTypeSelector extends StatelessWidget {
  final AccountType selected;
  final ValueChanged<AccountType> onChanged;
  const AccountTypeSelector(
      {super.key, required this.selected, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (final t in AccountType.values)
          Card(
            color: selected == t ? BunkerColors.cream : Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(
                color: selected == t
                    ? BunkerColors.gold
                    : BunkerColors.stone.withOpacity(0.3),
                width: selected == t ? 2 : 1,
              ),
            ),
            child: RadioListTile<AccountType>(
              value: t,
              groupValue: selected,
              activeColor: BunkerColors.gold,
              onChanged: (v) => onChanged(v ?? t),
              title: Text(t.label,
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(t.description),
              secondary: Icon(
                switch (t) {
                  AccountType.inmobiliaria => Icons.apartment,
                  AccountType.vendedorIndependiente => Icons.person_outline,
                  AccountType.comprador => Icons.search,
                  AccountType.comprarYVender => Icons.swap_horiz,
                },
                color: BunkerColors.gold,
              ),
            ),
          ),
      ],
    );
  }
}

class ProfileScreen extends StatefulWidget {
  final BunkerdwellRepository repo;

  /// Tipo de cuenta preseleccionado al registrarse
  /// (p. ej. inmobiliaria desde el bloque de Explorar).
  final AccountType? initialAccountType;

  /// Motivo por el que se pidió la cuenta (acción que la requiere);
  /// se muestra arriba del registro. Null en la pestaña Perfil.
  final String? reason;

  /// Se llama al crear la cuenta/entrar cuando el registro se abrió
  /// desde una acción, para regresar a ella.
  final VoidCallback? onAuthenticated;
  const ProfileScreen({
    super.key,
    required this.repo,
    this.initialAccountType,
    this.reason,
    this.onAuthenticated,
  });
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  /// Google/Apple vía Supabase OAuth (README §16). Sin backend
  /// conectado, el repositorio local devuelve el aviso de siempre.
  Future<void> _social(String provider) async {
    final error =
        await widget.repo.signInWithOAuth(provider.toLowerCase());
    if (!mounted) return;
    if (error != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error)));
    }
  }

  void _msg(String text) {
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(text)));
    }
  }

  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  late AccountType _accountType;

  @override
  void initState() {
    super.initState();
    _accountType = widget.initialAccountType ?? AccountType.comprador;
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.repo.user;
    if (user != null) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Align(
            alignment: Alignment.centerLeft,
            child: BunkerLogo(size: 42, plaque: true),
          ),
          const SizedBox(height: 14),
          Text('Hola, ${user.name}',
              style: Theme.of(context).textTheme.headlineMedium),
          Text(user.email),
          if (user.phone.isNotEmpty) Text(user.phone),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            Chip(label: Text(user.accountType.label)),
            if (user.accountType.needsVerification && !user.isAdmin)
              Chip(
                avatar: Icon(
                    user.isVerified ? Icons.verified : Icons.hourglass_top,
                    size: 18,
                    color: BunkerColors.black),
                label: Text(user.isVerified ? 'Verificado' : 'En revisión'),
                backgroundColor:
                    user.isVerified ? BunkerColors.gold : BunkerColors.cream,
              ),
            if (user.isAdmin)
              const Chip(
                  label: Text('ADMINISTRADOR BUNKERDWELL'),
                  backgroundColor: BunkerColors.gold),
          ]),
          if (user.accountType.needsVerification &&
              !user.isVerified &&
              !user.isAdmin)
            const Padding(
              padding: EdgeInsets.only(top: 10),
              child: Text(
                  'Tu cuenta está en revisión: Bunkerdwell verifica cada '
                  'inmobiliaria y vendedor independiente antes de publicar.'),
            ),
          const SizedBox(height: 24),
          if (user.accountType.canPublish) ...[
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () => Navigator.push(
                    context,
                    PremiumPageRoute(
                        builder: (_) => MyListingsScreen(repo: widget.repo))),
                icon: const Icon(Icons.list_alt),
                label: const Text('MIS PUBLICACIONES'),
              ),
            ),
            const SizedBox(height: 10),
          ],
          const Text(
            'Tu tipo de cuenta quedó fijo al registrarte. Para solicitar '
            'un cambio escribe a bunkerdwell@gmail.com.',
            style: TextStyle(color: BunkerColors.stone),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () => requestAccountTypeChange(user),
              icon: const Icon(Icons.mail_outline),
              label: const Text('SOLICITAR CAMBIO POR CORREO'),
            ),
          ),
          const SizedBox(height: 10),
          OutlinedButton(
              onPressed: () => widget.repo.signOut(),
              child: const Text('CERRAR SESIÓN')),
        ],
      );
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (widget.reason != null) ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: BunkerColors.black,
              border: Border.all(color: BunkerColors.gold),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(widget.reason!,
                style: const TextStyle(color: BunkerColors.cream)),
          ),
          const SizedBox(height: 16),
        ],
        const Align(
          alignment: Alignment.centerLeft,
          child: BunkerLogo(size: 42, plaque: true),
        ),
        const SizedBox(height: 14),
        Text('Tu cuenta', style: Theme.of(context).textTheme.headlineMedium),
        const Text(
            'Elige tu tipo de cuenta: en Bunkerdwell publican inmobiliarias '
            'y vendedores independientes verificados.'),
        const SizedBox(height: 16),
        // Auth real con Supabase (correo/contraseña + Google/Apple
        // OAuth) cuando el backend está conectado en lib/config.dart;
        // sin conectar, modo local. Apple es OBLIGATORIO en iOS si se
        // ofrece login social (App Store Guideline 4.8). README §16.
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
                backgroundColor: BunkerColors.black,
                foregroundColor: Colors.white),
            onPressed: () => _social('Apple'),
            icon: const Icon(Icons.apple),
            label: const Text('CONTINUAR CON APPLE'),
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: () => _social('Google'),
            icon: const Icon(Icons.g_mobiledata, size: 28),
            label: const Text('CONTINUAR CON GOOGLE'),
          ),
        ),
        const SizedBox(height: 16),
        const Row(children: [
          Expanded(child: Divider()),
          Padding(
              padding: EdgeInsets.symmetric(horizontal: 10),
              child: Text('o con tu correo')),
          Expanded(child: Divider()),
        ]),
        const SizedBox(height: 16),
        TextField(
            controller: _name,
            decoration: InputDecoration(
                labelText: _accountType == AccountType.inmobiliaria
                    ? 'Nombre de la inmobiliaria'
                    : 'Nombre')),
        const SizedBox(height: 12),
        TextField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(labelText: 'Correo')),
        const SizedBox(height: 12),
        TextField(
            controller: _password,
            obscureText: true,
            decoration: const InputDecoration(labelText: 'Contraseña')),
        const SizedBox(height: 12),
        TextField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(labelText: 'WhatsApp / teléfono')),
        const SizedBox(height: 12),
        const Text('Tipo de cuenta',
            style: TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        AccountTypeSelector(
          selected: _accountType,
          onChanged: (t) => setState(() => _accountType = t),
        ),
        const Padding(
          padding: EdgeInsets.only(top: 8),
          child: Text(
              'Elige bien: el tipo de cuenta queda fijo y no se puede '
              'cambiar después en la app. Para solicitar un cambio '
              'tendrás que escribir a bunkerdwell@gmail.com.'),
        ),
        if (_accountType.needsVerification)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text(
                'Las cuentas que publican pasan por verificación de '
                'Bunkerdwell antes de poder publicar.'),
          ),
        const SizedBox(height: 18),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: () async {
              if (_name.text.trim().isEmpty || !_email.text.contains('@')) {
                _msg('Escribe tu nombre y un correo válido.');
                return;
              }
              if (widget.repo.backendEnabled &&
                  _password.text.length < 6) {
                _msg('La contraseña debe tener al menos 6 caracteres.');
                return;
              }
              final error = await widget.repo.signUpWithPassword(
                UserProfile(
                  name: _name.text.trim(),
                  email: _email.text.trim(),
                  phone: _phone.text.trim(),
                  accountType: _accountType,
                ),
                _password.text,
              );
              if (error != null) {
                _msg(error);
                return;
              }
              if (_accountType.needsVerification) {
                _msg('Cuenta creada. Bunkerdwell la verificará antes '
                    'de que puedas publicar.');
              }
              // Regresa a la acción que pidió la cuenta, si aplica.
              widget.onAuthenticated?.call();
            },
            child: const Text('CREAR CUENTA'),
          ),
        ),
        const SizedBox(height: 6),
        TextButton(
          onPressed: () async {
            if (!_email.text.contains('@') || _password.text.isEmpty) {
              _msg('Escribe tu correo y contraseña para entrar.');
              return;
            }
            final error = await widget.repo.signInWithPassword(
                _email.text.trim(), _password.text);
            if (error != null) {
              _msg(error);
              return;
            }
            widget.onAuthenticated?.call();
          },
          child: const Text('Ya tengo cuenta, iniciar sesión'),
        ),
      ],
    );
  }
}

class AdminScreen extends StatelessWidget {
  final BunkerdwellRepository repo;
  const AdminScreen({super.key, required this.repo});
  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Panel Bunkerdwell',
            style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 16),
        _CalendlySettings(repo: repo),
        const SizedBox(height: 20),
        Text('Publicaciones pendientes (${repo.pendingProperties.length})',
            style: Theme.of(context).textTheme.titleLarge),
        if (repo.pendingProperties.isEmpty)
          const Text('No hay publicaciones por aprobar.'),
        for (final p in repo.pendingProperties)
          Card(
            color: Colors.white,
            child: ListTile(
              title: Text(p.title),
              subtitle: Text(
                  '${formatPrice(p)} · ${p.neighborhood}, ${p.city}\n'
                  '${p.publisherName} · ${p.publisherType.publisherLabel}'
                  '${p.publisherVerified ? ' · Verificado' : ''} · ${p.ownerEmail ?? ''}'),
              isThreeLine: true,
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                IconButton(
                  icon: const Icon(Icons.edit_outlined, color: BunkerColors.gold),
                  tooltip: 'Editar',
                  onPressed: () => _openAdminEditor(context, repo, p),
                ),
                IconButton(
                  icon: const Icon(Icons.check_circle, color: Colors.green),
                  onPressed: () =>
                      repo.setPropertyStatus(p.id, PropertyStatus.aprobada),
                ),
                IconButton(
                  icon: const Icon(Icons.cancel, color: Colors.red),
                  onPressed: () => _rejectWithFeedback(context, repo, p),
                ),
              ]),
            ),
          ),
        const SizedBox(height: 20),
        Row(children: [
          Expanded(
            child: Text('Todas las publicaciones (${repo.allProperties.length})',
                style: Theme.of(context).textTheme.titleLarge),
          ),
          ElevatedButton.icon(
            onPressed: () => _openAdminEditor(context, repo, null),
            icon: const Icon(Icons.add),
            label: const Text('NUEVA PROPIEDAD'),
          ),
        ]),
        const Text(
            'Edita precio, descripción, fotos, video, 360 o el enlace de '
            'recorrido de cualquier inmueble. Lo que crees aquí se publica '
            'al instante, sin aprobación.'),
        const SizedBox(height: 8),
        for (final p in repo.allProperties)
          Card(
            color: Colors.white,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Expanded(
                          child: Text(p.title,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w700))),
                      Chip(
                        label: Text(p.status.label),
                        backgroundColor: p.status == PropertyStatus.aprobada
                            ? BunkerColors.gold
                            : BunkerColors.cream,
                      ),
                    ]),
                    Text(
                        '${p.kind.label} · ${formatPrice(p)} · ${p.neighborhood}, ${p.city}\n'
                        '${p.publisherName} · ${p.publisherType.publisherLabel}'
                        '${p.hasVirtualTour || p.externalTourUrl != null ? ' · Con recorrido virtual' : ' · Sin recorrido'}',
                        style: const TextStyle(color: BunkerColors.stone)),
                    const SizedBox(height: 8),
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      ElevatedButton.icon(
                        onPressed: () => _openAdminEditor(context, repo, p),
                        icon: const Icon(Icons.edit_outlined, size: 18),
                        label: const Text('EDITAR'),
                      ),
                      if (p.status == PropertyStatus.aprobada)
                        OutlinedButton.icon(
                          onPressed: () => _confirmAdminAction(
                            context,
                            title: 'Despublicar inmueble',
                            message:
                                '"${p.title}" dejará de verse en el marketplace. Podrás volver a publicarlo cuando quieras.',
                            confirmLabel: 'DESPUBLICAR',
                            action: () => repo.setPropertyStatus(
                                p.id, PropertyStatus.despublicada),
                          ),
                          icon: const Icon(Icons.visibility_off_outlined,
                              size: 18),
                          label: const Text('DESPUBLICAR'),
                        )
                      else if (p.status == PropertyStatus.despublicada)
                        OutlinedButton.icon(
                          onPressed: () => repo.setPropertyStatus(
                              p.id, PropertyStatus.aprobada),
                          icon: const Icon(Icons.visibility_outlined, size: 18),
                          label: const Text('VOLVER A PUBLICAR'),
                        ),
                      OutlinedButton.icon(
                        onPressed: () => _confirmAdminAction(
                          context,
                          title: 'Eliminar publicación',
                          message:
                              '"${p.title}" se eliminará para siempre. Esta acción no se puede deshacer.',
                          confirmLabel: 'ELIMINAR',
                          action: () => repo.deleteProperty(p.id),
                        ),
                        icon: const Icon(Icons.delete_outline,
                            size: 18, color: Colors.red),
                        label: const Text('ELIMINAR',
                            style: TextStyle(color: Colors.red)),
                      ),
                    ]),
                  ]),
            ),
          ),
        const SizedBox(height: 20),
        Text('Verificación de cuentas',
            style: Theme.of(context).textTheme.titleLarge),
        const Text(
            'Inmobiliarias y vendedores independientes deben estar '
            'verificados por ti para poder publicar.'),
        const SizedBox(height: 8),
        Builder(builder: (context) {
          final publishers = repo.registeredUsers
              .where((u) => u.accountType.needsVerification && !u.isAdmin)
              .toList();
          if (publishers.isEmpty) {
            return const Text(
                'Aún no hay inmobiliarias ni vendedores independientes registrados.');
          }
          return Column(children: [
            for (final u in publishers)
              Card(
                color: Colors.white,
                child: ListTile(
                  leading: Icon(
                      u.accountType == AccountType.inmobiliaria
                          ? Icons.apartment
                          : Icons.person_outline,
                      color: BunkerColors.gold),
                  title: Row(children: [
                    Flexible(child: Text(u.name)),
                    if (u.isVerified) ...[
                      const SizedBox(width: 6),
                      const Icon(Icons.verified,
                          color: BunkerColors.gold, size: 18),
                    ],
                  ]),
                  subtitle: Text(
                      '${u.accountType.label} · ${u.email} · ${u.phone}\n'
                      '${u.isVerified ? 'Verificado: ya puede publicar' : 'Sin verificar: no puede publicar'}'),
                  isThreeLine: true,
                  trailing: u.isVerified
                      ? OutlinedButton(
                          onPressed: () =>
                              repo.setUserVerified(u.email, false),
                          child: const Text('QUITAR'),
                        )
                      : ElevatedButton(
                          onPressed: () =>
                              repo.setUserVerified(u.email, true),
                          child: const Text('VERIFICAR'),
                        ),
                ),
              ),
          ]);
        }),
        const SizedBox(height: 20),
        Text('Usuarios registrados (${repo.registeredUsers.length})',
            style: Theme.of(context).textTheme.titleLarge),
        for (final u in repo.registeredUsers)
          ListTile(
            leading: const Icon(Icons.person_outline, color: BunkerColors.gold),
            title: Text(u.name),
            subtitle: Text(
                '${u.email} · ${u.phone} · ${u.accountType.label}'
                '${u.accountType.needsVerification ? (u.isVerified ? ' · Verificado' : ' · Sin verificar') : ''}'),
          ),
        const SizedBox(height: 20),
        Text('Citas (${repo.appointments.length})',
            style: Theme.of(context).textTheme.titleLarge),
        for (final a in repo.appointments)
          ListTile(
            leading: const Icon(Icons.calendar_month, color: BunkerColors.gold),
            title: Text(a.propertyTitle),
            subtitle: Text(
                '${DateFormat('d MMM yyyy HH:mm', 'es_MX').format(a.dateTime)} · ${a.userEmail}'),
          ),
        const SizedBox(height: 20),
        Text('Valuaciones (${repo.valuations.length})',
            style: Theme.of(context).textTheme.titleLarge),
        for (final v in repo.valuations)
          ListTile(
            leading: const Icon(Icons.home_work_outlined, color: BunkerColors.gold),
            title: Text('${v.address}, ${v.city}'),
            subtitle: Text('${v.areaM2} m² · ${v.userEmail}'),
          ),
      ],
    );
  }
}


/// Abre el formulario en modo admin: [p] null = propiedad nueva que se
/// publica al instante; con [p] edita cualquier publicación existente.
void _openAdminEditor(
    BuildContext context, BunkerdwellRepository repo, Property? p) {
  Navigator.push(
      context,
      PremiumPageRoute(
          builder: (_) => Scaffold(
                appBar: AppBar(
                    title: Text(p == null
                        ? 'NUEVA PROPIEDAD'
                        : 'EDITAR PUBLICACIÓN')),
                body: SellScreen(repo: repo, editing: p, adminMode: true),
              )));
}

Future<void> _confirmAdminAction(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  required Future<void> Function() action,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar')),
        ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(confirmLabel)),
      ],
    ),
  );
  if (ok == true) await action();
}

/// Rechazar pide motivo/feedback: el vendedor lo ve en "Mis publicaciones"
/// y puede corregir y reenviar. Ejemplos típicos en inmuebles de lujo.
Future<void> _rejectWithFeedback(
    BuildContext context, BunkerdwellRepository repo, Property p) async {
  final controller = TextEditingController();
  const examples = [
    'Las fotos no están acordes al nivel de lujo que manejamos; sube fotos profesionales con buena luz.',
    'Faltan detalles de la publicación (precio, m², amenidades o descripción).',
    'Tu correo aún no está verificado; verifícalo y reenvía.',
  ];
  final feedback = await showDialog<String>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setLocal) => AlertDialog(
        title: const Text('Rechazar publicación'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(p.title),
            const SizedBox(height: 12),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final e in examples)
                ActionChip(
                  label: Text(e.split(';').first),
                  onPressed: () => setLocal(() => controller.text = e),
                ),
            ]),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: 'Motivo / feedback para el vendedor',
                hintText: 'Explícale qué corregir para aprobarla…',
              ),
            ),
          ]),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar')),
          ElevatedButton(
            onPressed: () {
              if (controller.text.trim().isEmpty) return;
              Navigator.pop(ctx, controller.text.trim());
            },
            child: const Text('RECHAZAR CON FEEDBACK'),
          ),
        ],
      ),
    ),
  );
  if (feedback != null) {
    await repo.setPropertyStatus(p.id, PropertyStatus.rechazada,
        feedback: feedback);
  }
}

/// Vista del vendedor: estado de sus publicaciones y feedback de Axel.
class MyListingsScreen extends StatelessWidget {
  final BunkerdwellRepository repo;
  const MyListingsScreen({super.key, required this.repo});
  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: repo,
      builder: (context, _) {
        final mine = repo.myProperties;
        return Scaffold(
          appBar: AppBar(title: const Text('MIS PUBLICACIONES')),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (mine.isEmpty)
                const Text(
                    'Aún no publicas inmuebles. Ve a Vender para publicar el primero.'),
              for (final p in mine)
                Card(
                  color: Colors.white,
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(children: [
                            Expanded(
                                child: Text(p.title,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w700))),
                            Chip(
                              label: Text(switch (p.status) {
                                PropertyStatus.pendiente => 'En revisión',
                                PropertyStatus.aprobada => 'Aprobada',
                                PropertyStatus.rechazada => 'Rechazada',
                                PropertyStatus.despublicada => 'Despublicada',
                              }),
                              backgroundColor: switch (p.status) {
                                PropertyStatus.pendiente => BunkerColors.cream,
                                PropertyStatus.aprobada => BunkerColors.gold,
                                PropertyStatus.rechazada =>
                                  const Color(0xFFF3D9D7),
                                PropertyStatus.despublicada => BunkerColors.cream,
                              },
                            ),
                          ]),
                          Text(
                              '${p.kind.label} · ${formatPrice(p)} · ${p.neighborhood}, ${p.city}',
                              style:
                                  const TextStyle(color: BunkerColors.stone)),
                          if (p.status == PropertyStatus.pendiente)
                            const Padding(
                              padding: EdgeInsets.only(top: 8),
                              child: Text(
                                  'Bunkerdwell está revisando tu publicación antes de lanzarla.'),
                            ),
                          if (p.adminFeedback != null) ...[
                            const SizedBox(height: 8),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: BunkerColors.cream,
                                border: Border.all(color: BunkerColors.gold),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                  'Feedback de Bunkerdwell: ${p.adminFeedback}'),
                            ),
                          ],
                          if (p.status == PropertyStatus.rechazada) ...[
                            const SizedBox(height: 10),
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton.icon(
                                onPressed: () => Navigator.push(
                                    context,
                                    PremiumPageRoute(
                                        builder: (_) => Scaffold(
                                              appBar: AppBar(
                                                  title: const Text(
                                                      'EDITAR PUBLICACIÓN')),
                                              body: SellScreen(
                                                  repo: repo, editing: p),
                                            ))),
                                icon: const Icon(Icons.edit_outlined),
                                label: const Text('EDITAR Y REENVIAR'),
                              ),
                            ),
                          ],
                        ]),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}


/// Enlace de Calendly editable por Axel sin tocar código: es el que
/// se abre dentro de la app al tocar "Agendar cita". Si lo deja
/// vacío, vuelve al enlace por defecto de config.dart.
class _CalendlySettings extends StatefulWidget {
  final BunkerdwellRepository repo;
  const _CalendlySettings({required this.repo});
  @override
  State<_CalendlySettings> createState() => _CalendlySettingsState();
}

class _CalendlySettingsState extends State<_CalendlySettings> {
  late final TextEditingController _controller =
      TextEditingController(text: widget.repo.calendlyUrl);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final url = _controller.text.trim();
    if (url.isNotEmpty &&
        !(url.startsWith('https://calendly.com/') ||
            url.startsWith('http://calendly.com/'))) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Pega un enlace válido de calendly.com')));
      return;
    }
    await widget.repo.setCalendlyUrl(url);
    if (!mounted) return;
    _controller.text = widget.repo.calendlyUrl;
    ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enlace de Calendly guardado')));
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Enlace de Calendly',
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 6),
          const Text(
            'Es el calendario que se abre dentro de la app al agendar '
            'una cita. Cámbialo aquí cuando quieras, sin tocar código. '
            'Si lo dejas vacío se usa el enlace por defecto.',
            style: TextStyle(color: BunkerColors.stone),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _controller,
            keyboardType: TextInputType.url,
            autocorrect: false,
            decoration: const InputDecoration(
              labelText: 'Enlace de Calendly',
              hintText: defaultCalendlyUrl,
              prefixIcon: Icon(Icons.calendar_month_outlined),
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          Row(children: [
            ElevatedButton.icon(
              onPressed: _save,
              icon: const Icon(Icons.save_outlined, size: 18),
              label: const Text('GUARDAR ENLACE'),
            ),
            const SizedBox(width: 10),
            OutlinedButton.icon(
              onPressed: () => launchUrl(
                Uri.parse(widget.repo.calendlyUrl),
                mode: LaunchMode.externalApplication,
              ),
              icon: const Icon(Icons.open_in_new, size: 18),
              label: const Text('PROBAR'),
              style: OutlinedButton.styleFrom(
                foregroundColor: BunkerColors.black,
                side: const BorderSide(color: BunkerColors.gold, width: 2),
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
              ),
            ),
          ]),
        ]),
      ),
    );
  }
}
