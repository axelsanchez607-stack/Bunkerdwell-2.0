import 'package:chewie/chewie.dart';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import '../models/models.dart';
import '../theme.dart';

/// Recorrido virtual a pantalla completa: pestañas Video / 360°.
class VirtualTourScreen extends StatefulWidget {
  final Property property;
  final VoidCallback onSchedule;
  const VirtualTourScreen({
    super.key,
    required this.property,
    required this.onSchedule,
  });

  @override
  State<VirtualTourScreen> createState() => _VirtualTourScreenState();
}

class _VirtualTourScreenState extends State<VirtualTourScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  VideoPlayerController? _video;
  ChewieController? _chewie;
  int _room = 0;

  bool get _hasVideo =>
      widget.property.videoUrl != null &&
      widget.property.videoUrl!.isNotEmpty;
  bool get _hasPanos => widget.property.panorama360Urls.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(
      length: (_hasVideo ? 1 : 0) + (_hasPanos ? 1 : 0),
      vsync: this,
    );
    if (_hasVideo) {
      _video = VideoPlayerController.networkUrl(
          Uri.parse(widget.property.videoUrl!))
        ..setLooping(true)
        ..setVolume(0) // autoplay silenciado
        ..initialize().then((_) {
          if (!mounted) return;
          setState(() {
            _chewie = ChewieController(
              videoPlayerController: _video!,
              autoPlay: true,
              looping: true,
              showControls: true,
              allowFullScreen: true,
              materialProgressColors: ChewieProgressColors(
                playedColor: BunkerColors.gold,
                handleColor: BunkerColors.gold,
                backgroundColor: Colors.white24,
                bufferedColor: Colors.white38,
              ),
            );
          });
        });
    }
  }

  @override
  void dispose() {
    _tabs.dispose();
    _chewie?.dispose();
    _video?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.property;
    return Scaffold(
      backgroundColor: BunkerColors.black,
      appBar: AppBar(
        title: Text('Recorrido virtual · ${p.title}',
            overflow: TextOverflow.ellipsis),
        bottom: TabBar(
          controller: _tabs,
          indicatorColor: BunkerColors.gold,
          labelColor: BunkerColors.gold,
          unselectedLabelColor: BunkerColors.cream,
          tabs: [
            if (_hasVideo) const Tab(icon: Icon(Icons.play_circle), text: 'Video'),
            if (_hasPanos) const Tab(icon: Icon(Icons.threesixty), text: '360°'),
          ],
        ),
      ),
      body: Stack(
        children: [
          TabBarView(
            controller: _tabs,
            children: [
              if (_hasVideo) _videoView(),
              if (_hasPanos) _panoView(),
            ],
          ),
          Positioned(
            left: 16,
            right: 16,
            bottom: 20,
            child: ElevatedButton.icon(
              onPressed: () {
                Navigator.of(context).pop();
                widget.onSchedule();
              },
              icon: const Icon(Icons.calendar_month),
              label: const Text('AGENDAR CITA'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _videoView() {
    if (_chewie == null) {
      return const Center(
        child: CircularProgressIndicator(color: BunkerColors.gold),
      );
    }
    return Center(
      child: AspectRatio(
        aspectRatio: _video!.value.aspectRatio == 0
            ? 9 / 16
            : _video!.value.aspectRatio,
        child: Chewie(controller: _chewie!),
      ),
    );
  }

  Widget _panoView() {
    final urls = widget.property.panorama360Urls;
    return Stack(
      children: [
        _PanoViewer(
          key: ValueKey(urls[_room]),
          imageUrl: urls[_room],
        ),
        if (urls.length > 1)
          Positioned(
            top: 12,
            left: 0,
            right: 0,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  for (var i = 0; i < urls.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text('Cuarto ${i + 1}'),
                        selected: _room == i,
                        selectedColor: BunkerColors.gold,
                        onSelected: (_) => setState(() => _room = i),
                      ),
                    ),
                ],
              ),
            ),
          ),
        const Positioned(
          bottom: 84,
          left: 0,
          right: 0,
          child: Center(
            child: Text('Arrastra para mirar alrededor',
                style: TextStyle(color: BunkerColors.cream, fontSize: 13)),
          ),
        ),
      ],
    );
  }
}

/// Visor 360° propio, sin paquetes externos.
///
/// Muestra una foto equirectangular (relación 2:1) ampliada y permite
/// arrastrar para mirar alrededor: horizontal con giro continuo (la imagen
/// se repite para dar la vuelta completa) y vertical con límite suave.
/// Reemplaza al paquete `panorama`, cuya dependencia motion_sensors usa
/// jcenter() y rompe la compilación con Gradle moderno.
class _PanoViewer extends StatefulWidget {
  final String imageUrl;
  const _PanoViewer({super.key, required this.imageUrl});

  @override
  State<_PanoViewer> createState() => _PanoViewerState();
}

class _PanoViewerState extends State<_PanoViewer> {
  /// Desplazamiento horizontal como fracción del ancho total (0..1, cíclico).
  double _panX = 0.5;

  /// Desplazamiento vertical como fracción del recorrido posible (-1..1).
  double _panY = 0;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final viewH = constraints.maxHeight;
        // Imagen más alta que la pantalla para poder mirar arriba/abajo;
        // el ancho sigue la relación equirectangular 2:1.
        final imgH = viewH * 1.6;
        final imgW = imgH * 2;
        final maxY = (imgH - viewH) / 2;
        final offsetX = -_panX * imgW;
        final offsetY = -maxY + _panY * maxY;

        Widget panoImage() => Image.network(
              widget.imageUrl,
              width: imgW,
              height: imgH,
              fit: BoxFit.cover,
              loadingBuilder: (context, child, progress) => progress == null
                  ? child
                  : const Center(
                      child: CircularProgressIndicator(
                          color: BunkerColors.gold),
                    ),
              errorBuilder: (context, error, stack) => const Center(
                child: Text('No se pudo cargar la foto 360°',
                    style: TextStyle(color: BunkerColors.cream)),
              ),
            );

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onPanUpdate: (details) {
            setState(() {
              // Arrastrar a la derecha gira la vista a la izquierda, como
              // al mirar alrededor dentro del cuarto.
              _panX = (_panX - details.delta.dx / imgW) % 1.0;
              _panY = (_panY + details.delta.dy / (maxY * 2 + 1))
                  .clamp(-1.0, 1.0);
            });
          },
          child: ClipRect(
            child: Stack(
              children: [
                // Dos copias lado a lado para que el giro horizontal
                // sea continuo, sin costura visible al dar la vuelta.
                Positioned(
                  left: offsetX,
                  top: offsetY,
                  child: panoImage(),
                ),
                Positioned(
                  left: offsetX + imgW,
                  top: offsetY,
                  child: panoImage(),
                ),
                // Viñeta suave para dar profundidad.
                Positioned.fill(
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: RadialGradient(
                          radius: 1.1,
                          colors: [
                            Colors.transparent,
                            Colors.black.withValues(alpha: 0.35),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
