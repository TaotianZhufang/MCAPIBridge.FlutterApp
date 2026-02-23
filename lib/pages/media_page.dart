import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:file_picker/file_picker.dart';
import 'package:ffmpeg_kit_flutter_new_full/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new_full/return_code.dart';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:mcapibridge/mcapibridge.dart';
import 'package:path_provider/path_provider.dart';

class MediaPage extends StatefulWidget {
  final Minecraft? mc;
  const MediaPage({super.key, required this.mc});

  @override
  State<MediaPage> createState() => _MediaPageState();
}

class _MediaPageState extends State<MediaPage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  bool get _isConnected => widget.mc?.connected ?? false;
  bool get _videoFeatureSupported =>
      Platform.isAndroid || Platform.isIOS || Platform.isMacOS;

  // 闁冲厜鍋撻柍鍏夊亾 Screen 闁冲厜鍋撻柍鍏夊亾
  int _screenId = 1;
  List<ScreenLocation> _screenLocations = [];
  int _imageWidth = 640;
  int _imageHeight = 360;
  int _imageQuality = 80;
  final _screenIdCtrl = TextEditingController(text: '1');
  final _renderWidthCtrl = TextEditingController(text: '640');
  final _renderHeightCtrl = TextEditingController(text: '360');
  final _renderQualityCtrl = TextEditingController(text: '80');
  final _imagePathCtrl = TextEditingController();
  bool _imagePicking = false;

  // 闁冲厜鍋撻柍鍏夊亾 Audio 闁冲厜鍋撻柍鍏夊亾
  String _audioId = 'audio_1';
  bool _audioLoading = false;
  bool _audioPicking = false;
  bool _audio3D = false;
  double _audioVolume = 1.0;
  bool _audioLoop = false;
  final _audioPathCtrl = TextEditingController();
  final _audioIdCtrl = TextEditingController(text: 'audio_1');
  final _audioXCtrl = TextEditingController(text: '0');
  final _audioYCtrl = TextEditingController(text: '80');
  final _audioZCtrl = TextEditingController(text: '0');
  final _audioDimCtrl = TextEditingController();

  // 闁冲厜鍋撻柍鍏夊亾 Video 闁冲厜鍋撻柍鍏夊亾
  final _videoPathCtrl = TextEditingController();
  final _videoAudioIdCtrl = TextEditingController(text: 'movie_snd');
  bool _videoPicking = false;
  bool _videoPreparing = false;
  bool _videoPlaying = false;
  bool _videoLoop = false;
  bool _videoUseAudio = true;
  int _videoFps = 20;
  String _videoStatus = 'Idle';
  bool _videoStopRequested = false;
  final List<String> _activeVideoAudioIds = [];
  String? _videoWorkDir;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _videoStopRequested = true;
    _tabController.dispose();
    _screenIdCtrl.dispose();
    _renderWidthCtrl.dispose();
    _renderHeightCtrl.dispose();
    _renderQualityCtrl.dispose();
    _imagePathCtrl.dispose();
    _audioPathCtrl.dispose();
    _audioIdCtrl.dispose();
    _audioXCtrl.dispose();
    _audioYCtrl.dispose();
    _audioZCtrl.dispose();
    _audioDimCtrl.dispose();
    _videoPathCtrl.dispose();
    _videoAudioIdCtrl.dispose();
    super.dispose();
  }

  void _snack(String msg, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError ? Colors.red : Colors.green,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<String?> _pickAndCacheFile({
    required List<String> allowedExtensions,
    required String subDir,
  }) async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: allowedExtensions,
      allowMultiple: false,
      withData: false,
    );
    if (result == null || result.files.isEmpty) return null;

    final selected = result.files.single;
    final sourcePath = selected.path;
    if (sourcePath == null) return null;

    final sourceFile = File(sourcePath);
    if (!await sourceFile.exists()) {
      _snack('Selected file not found', isError: true);
      return null;
    }

    final appDir = await getApplicationSupportDirectory();
    final mediaDir = Directory(
      '${appDir.path}${Platform.pathSeparator}media${Platform.pathSeparator}$subDir',
    );
    if (!await mediaDir.exists()) {
      await mediaDir.create(recursive: true);
    }

    final safeName = selected.name.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    final targetPath =
        '${mediaDir.path}${Platform.pathSeparator}${DateTime.now().millisecondsSinceEpoch}_$safeName';
    await sourceFile.copy(targetPath);
    return targetPath;
  }

  Future<void> _pickImageFile() async {
    setState(() => _imagePicking = true);
    try {
      final path = await _pickAndCacheFile(
        allowedExtensions: ['png', 'jpg', 'jpeg', 'bmp', 'webp'],
        subDir: 'images',
      );
      if (path != null) {
        setState(() => _imagePathCtrl.text = path);
        _snack('Image selected');
      }
    } catch (e) {
      _snack('Pick image failed: $e', isError: true);
    } finally {
      if (mounted) setState(() => _imagePicking = false);
    }
  }

  Future<void> _pickAudioFile() async {
    setState(() => _audioPicking = true);
    try {
      final path = await _pickAndCacheFile(
        allowedExtensions: ['wav'],
        subDir: 'audio',
      );
      if (path != null) {
        setState(() => _audioPathCtrl.text = path);
        _snack('WAV selected');
      }
    } catch (e) {
      _snack('Pick audio failed: $e', isError: true);
    } finally {
      if (mounted) setState(() => _audioPicking = false);
    }
  }

  bool _applyMediaInputs() {
    final screenId = int.tryParse(_screenIdCtrl.text.trim());
    final width = int.tryParse(_renderWidthCtrl.text.trim());
    final height = int.tryParse(_renderHeightCtrl.text.trim());
    final quality = int.tryParse(_renderQualityCtrl.text.trim());

    if (screenId == null || screenId <= 0) {
      _snack('Screen ID must be > 0', isError: true);
      return false;
    }
    if (width == null || width < 16) {
      _snack('Width must be >= 16', isError: true);
      return false;
    }
    if (height == null || height < 16) {
      _snack('Height must be >= 16', isError: true);
      return false;
    }
    if (quality == null || quality < 1 || quality > 100) {
      _snack('Quality must be 1-100', isError: true);
      return false;
    }

    _screenId = screenId;
    _imageWidth = width;
    _imageHeight = height;
    _imageQuality = quality;
    return true;
  }

  img.Image _fitImageWithBlackBars(img.Image source, int targetW, int targetH) {
    final scale = math.min(targetW / source.width, targetH / source.height);
    final fitW = math.max(1, (source.width * scale).round());
    final fitH = math.max(1, (source.height * scale).round());
    final resized = img.copyResize(source, width: fitW, height: fitH);
    final canvas = img.Image(width: targetW, height: targetH);
    img.compositeImage(
      canvas,
      resized,
      dstX: (targetW - fitW) ~/ 2,
      dstY: (targetH - fitH) ~/ 2,
    );
    return canvas;
  }

  int _toFfmpegJpegQ() {
    final q = (31 - (_imageQuality * 0.29)).round();
    return q.clamp(2, 31);
  }

  Future<void> _runFfmpeg(List<String> arguments, String stepName) async {
    if (!_videoFeatureSupported) {
      throw UnsupportedError(
        'Video playback is supported only on Android, iOS, and macOS.',
      );
    }
    final session = await FFmpegKit.executeWithArguments(arguments);
    final returnCode = await session.getReturnCode();
    if (ReturnCode.isSuccess(returnCode)) return;

    final output = (await session.getOutput() ?? '').trim();
    final tail = output.length > 300
        ? output.substring(output.length - 300)
        : output;
    throw Exception(
      '$stepName failed (code=${returnCode?.getValue() ?? -1}). $tail',
    );
  }

  Future<void> _pickVideoFile() async {
    if (!_videoFeatureSupported) {
      _snack(
        'Video is not supported on ${Platform.operatingSystem}. Supported: Android/iOS/macOS.',
        isError: true,
      );
      return;
    }
    setState(() => _videoPicking = true);
    try {
      final path = await _pickAndCacheFile(
        allowedExtensions: ['mp4', 'mov', 'mkv', 'avi', 'webm'],
        subDir: 'video',
      );
      if (path != null) {
        setState(() => _videoPathCtrl.text = path);
        _snack('Video selected');
      }
    } catch (e) {
      _snack('Pick video failed: $e', isError: true);
    } finally {
      if (mounted) setState(() => _videoPicking = false);
    }
  }

  Future<void> _cleanupVideoResources() async {
    final mc = widget.mc;
    if (mc != null && mc.connected) {
      for (final id in _activeVideoAudioIds) {
        try {
          mc.audio.stop('@a', id);
          mc.audio.unload('@a', id);
        } catch (_) {}
      }
    }
    _activeVideoAudioIds.clear();

    final workDir = _videoWorkDir;
    _videoWorkDir = null;
    if (workDir != null) {
      try {
        final dir = Directory(workDir);
        if (await dir.exists()) {
          await dir.delete(recursive: true);
        }
      } catch (_) {}
    }
  }

  Future<void> _stopVideoPlayback() async {
    if (!_videoPreparing && !_videoPlaying) return;
    _videoStopRequested = true;
    try {
      await FFmpegKit.cancel();
    } catch (_) {}
    await _cleanupVideoResources();
    if (!mounted) return;
    setState(() {
      _videoPreparing = false;
      _videoPlaying = false;
      _videoStatus = 'Stopped';
    });
    _snack('Video stopped');
  }

  Future<void> _startVideoPlayback() async {
    if (_videoPreparing || _videoPlaying) return;
    if (!_videoFeatureSupported) {
      _snack(
        'Video is not supported on ${Platform.operatingSystem}. Supported: Android/iOS/macOS.',
        isError: true,
      );
      return;
    }
    if (!_isConnected) {
      _snack('Please connect first', isError: true);
      return;
    }
    if (!_applyMediaInputs()) return;

    final mc = widget.mc!;
    final videoPath = _videoPathCtrl.text.trim();
    if (videoPath.isEmpty) {
      _snack('Please choose a video file first', isError: true);
      return;
    }
    if (!await File(videoPath).exists()) {
      _snack('Video file not found', isError: true);
      return;
    }

    _videoStopRequested = false;
    await _cleanupVideoResources();
    if (!mounted) return;

    setState(() {
      _videoPreparing = true;
      _videoPlaying = false;
      _videoStatus = 'Preparing video...';
    });

    try {
      final tempDir = await getTemporaryDirectory();
      final workDir = Directory(
        '${tempDir.path}${Platform.pathSeparator}mcapi_video_${DateTime.now().millisecondsSinceEpoch}',
      );
      await workDir.create(recursive: true);
      final framesDir = Directory(
        '${workDir.path}${Platform.pathSeparator}frames',
      );
      await framesDir.create(recursive: true);
      _videoWorkDir = workDir.path;

      if (mounted) {
        setState(() => _videoStatus = 'Extracting frames...');
      }
      final vf =
          'fps=$_videoFps,scale=$_imageWidth:$_imageHeight:force_original_aspect_ratio=decrease,pad=$_imageWidth:$_imageHeight:(ow-iw)/2:(oh-ih)/2:black';
      await _runFfmpeg([
        '-y',
        '-i',
        videoPath,
        '-vf',
        vf,
        '-q:v',
        '${_toFfmpegJpegQ()}',
        '${framesDir.path}${Platform.pathSeparator}frame_%06d.jpg',
      ], 'Frame extraction');

      if (_videoStopRequested) return;

      final frameFiles =
          framesDir
              .listSync()
              .whereType<File>()
              .where((f) => f.path.toLowerCase().endsWith('.jpg'))
              .toList()
            ..sort((a, b) => a.path.compareTo(b.path));
      if (frameFiles.isEmpty) {
        throw Exception('No frames generated from video');
      }

      final locations = await mc.getScreenLocations(_screenId);
      if (mounted) {
        setState(() => _screenLocations = locations);
      }

      if (_videoUseAudio) {
        if (mounted) {
          setState(() => _videoStatus = 'Extracting audio...');
        }
        final audioPath = '${workDir.path}${Platform.pathSeparator}audio.wav';
        await _runFfmpeg([
          '-y',
          '-i',
          videoPath,
          '-vn',
          '-ac',
          '1',
          '-ar',
          '44100',
          '-acodec',
          'pcm_s16le',
          audioPath,
        ], 'Audio extraction');

        if (_videoStopRequested) return;

        final baseAudioId = _videoAudioIdCtrl.text.trim().isEmpty
            ? 'movie_snd'
            : _videoAudioIdCtrl.text.trim();
        mc.audio.reset();
        await Future.delayed(const Duration(milliseconds: 200));
        await mc.audio.loadWav('@a', baseAudioId, audioPath);
        await Future.delayed(const Duration(milliseconds: 500));

        if (locations.isNotEmpty) {
          for (var i = 0; i < locations.length; i++) {
            final aid = i == 0 ? baseAudioId : '${baseAudioId}_$i';
            if (i > 0) {
              mc.audio.clone('@a', baseAudioId, aid);
            }
            final loc = locations[i];
            mc.audio.play3d(
              '@a',
              aid,
              loc.x,
              loc.y,
              loc.z,
              volume: 1.0,
              loop: _videoLoop,
              dimension: loc.dimension,
            );
            _activeVideoAudioIds.add(aid);
          }
        } else {
          mc.audio.play('@a', baseAudioId, volume: 1.0, loop: _videoLoop);
          _activeVideoAudioIds.add(baseAudioId);
        }
      }

      if (_videoStopRequested) return;
      if (mounted) {
        setState(() {
          _videoPreparing = false;
          _videoPlaying = true;
          _videoStatus = 'Playing...';
        });
      }

      final frameIntervalMs = (1000 / _videoFps).round().clamp(1, 1000);

      do {
        final loopStartMs = DateTime.now().millisecondsSinceEpoch;
        var frameIndex = 0;
        for (final frame in frameFiles) {
          if (_videoStopRequested || !mc.connected) break;

          final targetMs = frameIndex * frameIntervalMs;
          final nowMs = DateTime.now().millisecondsSinceEpoch - loopStartMs;
          if (nowMs < targetMs) {
            await Future.delayed(Duration(milliseconds: targetMs - nowMs));
          }

          final bytes = await frame.readAsBytes();
          mc.updateScreen(_screenId, base64Encode(bytes));

          if (_activeVideoAudioIds.isNotEmpty && frameIndex % _videoFps == 0) {
            final progress = frameIndex / _videoFps;
            for (final aid in _activeVideoAudioIds) {
              mc.audio.syncProgress(aid, progress);
            }
          }

          frameIndex++;
          if (mounted && frameIndex % (_videoFps * 2) == 0) {
            setState(() => _videoStatus = 'Playing frame $frameIndex');
          }
        }
        if (_videoStopRequested || !mc.connected || !_videoLoop) break;
      } while (true);

      if (!_videoStopRequested) {
        _snack('Video playback finished');
      }
    } catch (e) {
      if (!_videoStopRequested) {
        _snack('Video error: $e', isError: true);
      }
    } finally {
      await _cleanupVideoResources();
      if (mounted) {
        setState(() {
          _videoPreparing = false;
          _videoPlaying = false;
          if (_videoStopRequested) {
            _videoStatus = 'Stopped';
          } else {
            _videoStatus = 'Finished';
          }
        });
      }
    }
  }

  // 闁冲厜鍋撻柍鍏夊亾 Screen actions 闁冲厜鍋撻柍鍏夊亾

  Future<void> _findScreens() async {
    if (!_applyMediaInputs()) return;
    try {
      final locs = await widget.mc!.getScreenLocations(_screenId);
      setState(() => _screenLocations = locs);
      _snack('Found ${locs.length} screen(s)');
    } catch (e) {
      _snack('Error: $e', isError: true);
    }
  }

  Future<void> _sendImage() async {
    if (!_applyMediaInputs()) return;
    final path = _imagePathCtrl.text.trim();
    if (path.isEmpty) {
      _snack('Please choose an image first', isError: true);
      return;
    }
    final file = File(path);
    if (!await file.exists()) {
      _snack('File not found', isError: true);
      return;
    }
    try {
      final bytes = await file.readAsBytes();
      final decoded = img.decodeImage(bytes);
      if (decoded == null) {
        _snack('Failed to decode image', isError: true);
        return;
      }
      final fitted = _fitImageWithBlackBars(decoded, _imageWidth, _imageHeight);
      final encoded = img.encodeJpg(fitted, quality: _imageQuality);
      widget.mc!.updateScreen(_screenId, base64Encode(encoded));
      _snack('Image sent to screen $_screenId');
    } catch (e) {
      _snack('Error: $e', isError: true);
    }
  }

  // 闁冲厜鍋撻柍鍏夊亾 Audio actions 闁冲厜鍋撻柍鍏夊亾

  Future<void> _loadAudio() async {
    final path = _audioPathCtrl.text.trim();
    if (path.isEmpty) {
      _snack('Please choose a WAV file first', isError: true);
      return;
    }
    final file = File(path);
    if (!await file.exists()) {
      _snack('File not found', isError: true);
      return;
    }
    setState(() => _audioLoading = true);
    try {
      _audioId = _audioIdCtrl.text.trim();
      await widget.mc!.audio.loadWav('@a', _audioId, path);
      _snack('Audio loaded: $_audioId');
    } catch (e) {
      _snack('Error: $e', isError: true);
    } finally {
      setState(() => _audioLoading = false);
    }
  }

  void _playAudio() {
    _audioId = _audioIdCtrl.text.trim();
    if (_audio3D) {
      final x = double.tryParse(_audioXCtrl.text) ?? 0;
      final y = double.tryParse(_audioYCtrl.text) ?? 80;
      final z = double.tryParse(_audioZCtrl.text) ?? 0;
      final dim = _audioDimCtrl.text.trim();
      widget.mc!.audio.play3d(
        '@a',
        _audioId,
        x,
        y,
        z,
        volume: _audioVolume,
        loop: _audioLoop,
        dimension: dim,
      );
      _snack('3D play at ($x, $y, $z)');
    } else {
      widget.mc!.audio.play(
        '@a',
        _audioId,
        volume: _audioVolume,
        loop: _audioLoop,
      );
      _snack('Playing: $_audioId');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_isConnected) {
      return const Center(
        child: Text(
          'Please connect to a server first',
          style: TextStyle(color: Colors.white),
        ),
      );
    }

    return Column(
      children: [
        TabBar(
          controller: _tabController,
          tabs: [
            const Tab(icon: Icon(Icons.tv), text: 'Screen'),
            const Tab(icon: Icon(Icons.audiotrack), text: 'Audio'),
            Tab(
              icon: const Icon(Icons.movie),
              text: _videoFeatureSupported ? 'Video' : 'Video (N/A)',
            ),
          ],
        ),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [_buildScreenTab(), _buildAudioTab(), _buildVideoTab()],
          ),
        ),
      ],
    );
  }

  // ========== Screen Tab ==========

  Widget _buildScreenTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Screen',
            style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          _section(
            title: 'Screen ID',
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _screenIdCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Screen ID',
                      hintText: '1',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    keyboardType: TextInputType.number,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _findScreens,
                    icon: const Icon(Icons.search, size: 18),
                    label: const Text('Find'),
                  ),
                ),
              ],
            ),
          ),
          if (_screenLocations.isNotEmpty) ...[
            const SizedBox(height: 8),
            _section(
              title: 'Found Screens (${_screenLocations.length})',
              child: Column(
                children: _screenLocations
                    .map(
                      (loc) => ListTile(
                        dense: true,
                        leading: const Icon(Icons.tv, size: 18),
                        title: Text(
                          '${loc.x.toStringAsFixed(1)}, ${loc.y.toStringAsFixed(1)}, ${loc.z.toStringAsFixed(1)}',
                        ),
                        subtitle: Text(
                          loc.dimension,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),
          ],
          const SizedBox(height: 16),
          _section(
            title: 'Render Settings (Image & Video)',
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _renderWidthCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Width',
                          hintText: '640',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        keyboardType: TextInputType.number,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _renderHeightCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Height',
                          hintText: '360',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        keyboardType: TextInputType.number,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _renderQualityCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Quality',
                          hintText: '80',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        keyboardType: TextInputType.number,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () {
                      if (_applyMediaInputs()) {
                        setState(() {});
                        _snack(
                          'Applied: ${_imageWidth}x$_imageHeight @ $_imageQuality%',
                        );
                      }
                    },
                    icon: const Icon(Icons.tune),
                    label: const Text('Apply Render Settings'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _section(
            title: 'Send Image',
            child: Column(
              children: [
                TextField(
                  controller: _imagePathCtrl,
                  readOnly: true,
                  decoration: const InputDecoration(
                    labelText: 'Image File Path',
                    hintText: 'Choose an image file',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.image),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _imagePicking ? null : _pickImageFile,
                    icon: _imagePicking
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.folder_open),
                    label: Text(_imagePicking ? 'Choosing...' : 'Choose Image'),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _sendImage,
                    icon: const Icon(Icons.send),
                    label: const Text('Send to Screen'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _tipCard([
            '1. Place mcapibridge:screen blocks in Minecraft',
            '2. Input screen/render settings and click "Find"',
            '3. Choose image file (JPG/PNG)',
            '4. Click "Send to Screen"',
          ]),
        ],
      ),
    );
  }

  // ========== Audio Tab ==========

  Widget _buildAudioTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Audio',
            style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),

          _section(
            title: 'Load WAV File',
            child: Column(
              children: [
                TextField(
                  controller: _audioPathCtrl,
                  readOnly: true,
                  decoration: const InputDecoration(
                    labelText: 'WAV File Path',
                    hintText: 'Choose a WAV file',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.audiotrack),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _audioPicking ? null : _pickAudioFile,
                    icon: _audioPicking
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.folder_open),
                    label: Text(_audioPicking ? 'Choosing...' : 'Choose WAV'),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _audioIdCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Audio ID',
                          hintText: 'audio_1',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    FilledButton.icon(
                      onPressed: _audioLoading ? null : _loadAudio,
                      icon: _audioLoading
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.upload, size: 18),
                      label: Text(_audioLoading ? 'Loading...' : 'Load'),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // 闁圭虎鍘介弬浣烘媼閸撗呮瀭
          _section(
            title: 'Playback Settings',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Loop
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Loop'),
                  value: _audioLoop,
                  onChanged: (v) => setState(() => _audioLoop = v),
                ),

                // Volume
                Row(
                  children: [
                    const Text(
                      'Volume',
                      style: TextStyle(color: Colors.white70),
                    ),
                    const Spacer(),
                    Text(
                      '${(_audioVolume * 100).toInt()}%',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                Slider(
                  value: _audioVolume,
                  min: 0,
                  max: 1,
                  divisions: 10,
                  onChanged: (v) => setState(() => _audioVolume = v),
                ),

                const Divider(),

                // 3D positional audio
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: const Text('3D Positional Audio'),
                  subtitle: const Text('Sound at a world position'),
                  value: _audio3D,
                  onChanged: (v) => setState(() => _audio3D = v),
                ),

                if (_audio3D) ...[
                  const SizedBox(height: 10),
                  // X Y Z
                  Row(
                    children: [
                      Expanded(child: _numField(_audioXCtrl, 'X')),
                      const SizedBox(width: 8),
                      Expanded(child: _numField(_audioYCtrl, 'Y')),
                      const SizedBox(width: 8),
                      Expanded(child: _numField(_audioZCtrl, 'Z')),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _audioDimCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Dimension / Player (optional)',
                      hintText: 'Leave empty for default',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(height: 16),

          _section(
            title: 'Controls',
            child: Column(
              children: [
                // Play / Stop
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: _playAudio,
                        icon: const Icon(Icons.play_arrow),
                        label: const Text('Play'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          widget.mc!.audio.stop('@a', _audioIdCtrl.text.trim());
                          _snack('Stopped');
                        },
                        icon: const Icon(Icons.stop),
                        label: const Text('Stop'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          widget.mc!.audio.pause(
                            '@a',
                            _audioIdCtrl.text.trim(),
                          );
                          _snack('Paused');
                        },
                        icon: const Icon(Icons.pause),
                        label: const Text('Pause'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          widget.mc!.audio.reset();
                          _snack('Audio reset');
                        },
                        icon: const Icon(Icons.refresh),
                        label: const Text('Reset All'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.red,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),
          _tipCard([
            '1. WAV files only (16-bit PCM recommended)',
            '2. Stereo auto-converted to mono',
            '3. Dimension can be a player name',
            '4. "Reset All" clears all audio for all players',
          ]),
        ],
      ),
    );
  }

  // ========== Video Tab ==========

  Widget _buildUnsupportedVideoTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Video',
            style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          _section(
            title: 'Unavailable on this platform',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Current platform: ${Platform.operatingSystem}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Built-in video playback uses ffmpeg_kit_flutter_new_full, which currently supports Android, iOS, and macOS.',
                ),
                const SizedBox(height: 12),
                const Text(
                  'On Windows/Linux, keep using image and audio features, or pre-process video frames/audio externally and stream them manually.',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVideoTab() {
    if (!_videoFeatureSupported) {
      return _buildUnsupportedVideoTab();
    }
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Video',
            style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          _section(
            title: 'Select Video',
            child: Column(
              children: [
                TextField(
                  controller: _videoPathCtrl,
                  readOnly: true,
                  decoration: const InputDecoration(
                    labelText: 'Video File Path',
                    hintText: 'Choose an MP4/MOV/MKV/AVI/WEBM file',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.movie),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _videoPicking ? null : _pickVideoFile,
                    icon: _videoPicking
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.folder_open),
                    label: Text(_videoPicking ? 'Choosing...' : 'Choose Video'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _section(
            title: 'Playback Settings',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _renderWidthCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Width',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        keyboardType: TextInputType.number,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _renderHeightCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Height',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        keyboardType: TextInputType.number,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _renderQualityCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Quality',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        keyboardType: TextInputType.number,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () {
                      if (_applyMediaInputs()) {
                        setState(() {});
                        _snack(
                          'Applied: ${_imageWidth}x$_imageHeight @ $_imageQuality%',
                        );
                      }
                    },
                    icon: const Icon(Icons.tune),
                    label: const Text('Apply Render Settings'),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Text('FPS', style: TextStyle(color: Colors.white70)),
                    const Spacer(),
                    Text(
                      '$_videoFps',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                Slider(
                  value: _videoFps.toDouble(),
                  min: 8,
                  max: 30,
                  divisions: 22,
                  label: '$_videoFps',
                  onChanged: (v) => setState(() => _videoFps = v.round()),
                ),
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Loop Video'),
                  value: _videoLoop,
                  onChanged: (v) => setState(() => _videoLoop = v),
                ),
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Use Audio'),
                  subtitle: const Text('Extract WAV and play with video'),
                  value: _videoUseAudio,
                  onChanged: (v) => setState(() => _videoUseAudio = v),
                ),
                if (_videoUseAudio) ...[
                  const SizedBox(height: 8),
                  TextField(
                    controller: _videoAudioIdCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Audio Base ID',
                      hintText: 'movie_snd',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          _section(
            title: 'Controls',
            child: Column(
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.blue.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'Status: $_videoStatus',
                    style: TextStyle(color: Colors.blue[200]),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: (_videoPreparing || _videoPlaying)
                            ? null
                            : _startVideoPlayback,
                        icon: _videoPreparing
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.play_arrow),
                        label: Text(_videoPreparing ? 'Preparing...' : 'Start'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: (_videoPreparing || _videoPlaying)
                            ? _stopVideoPlayback
                            : null,
                        icon: const Icon(Icons.stop),
                        label: const Text('Stop'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.red,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _tipCard([
            '1. Set Screen ID and render settings first',
            '2. Choose a video file',
            '3. Press Start to auto extract and stream',
            '4. Lower FPS/resolution if you see lag',
          ]),
        ],
      ),
    );
  }

  // ========== Helpers ==========

  Widget _section({required String title, required Widget child}) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }

  Widget _numField(TextEditingController c, String label) {
    return TextField(
      controller: c,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
        isDense: true,
      ),
      keyboardType: const TextInputType.numberWithOptions(
        signed: true,
        decimal: true,
      ),
      textAlign: TextAlign.center,
    );
  }

  Widget _tipCard(List<String> tips) {
    return Card(
      color: Colors.blue.withValues(alpha: 0.07),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.lightbulb_outline, color: Colors.blue, size: 18),
                SizedBox(width: 6),
                Text(
                  'Tips',
                  style: TextStyle(
                    color: Colors.blue,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ...tips.map(
              (t) => Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  t,
                  style: TextStyle(color: Colors.blue[200], fontSize: 13),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
