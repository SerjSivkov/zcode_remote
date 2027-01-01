import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../l10n/app_localizations.dart';
import '../models/zcode_session.dart';
import '../relay/zcode_auth.dart';
import '../utils/web_session_seed.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../theme/theme_controller.dart';

/// Embedded viewer for a single zcode remote session.
///
/// Wraps the session URL in a [WebViewWidget] and layers on mobile comforts:
/// pull-to-reload, zoom in/out, fullscreen (immersive) mode, orientation
/// toggle, back/forward navigation and open-in-external-browser.
class ViewerScreen extends StatefulWidget {
  const ViewerScreen({super.key, required this.session});

  final ZcodeSession session;

  @override
  State<ViewerScreen> createState() => _ViewerScreenState();
}

class _ViewerScreenState extends State<ViewerScreen> {
  late final WebViewController _controller;

  int _loadingProgress = 0;
  bool get _isLoading => _loadingProgress < 100;
  bool _hasError = false;
  String? _errorText;
  bool _isFullscreen = false;
  bool _pinchZoomEnabled = false; // ignore: prefer_final_fields
  bool _webSessionReloaded = false;

  /// Applied CSS zoom factor for the page (text + layout).
  double _zoom = 1.0;
  static const _zoomStep = 0.1;
  static const _minZoom = 0.5;
  static const _maxZoom = 2.5;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setUserAgent(
        'Mozilla/5.0 (Linux; Android 13; Mobile) AppleWebKit/537.36 '
        '(KHTML, like Gecko) Chrome/120.0.0.0 Mobile Safari/537.36 '
        'ZCodeRemote/1.1',
      )
      ..setBackgroundColor(const Color(0xFF1E1E1E))
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (progress) =>
              setState(() => _loadingProgress = progress),
          onPageStarted: (_) {
            setState(() {
              _hasError = false;
              _errorText = null;
            });
            _injectThemeBeforeLoad();
          },
          onPageFinished: (url) async {
            debugPrint('[webview] finished url=$url');
            await _ensureWebSessionSeeded();
            await _persistSessionCookie();
            await _injectThemePreference();
            await _applyZoom();
            if (_pinchZoomEnabled) await _enablePinchZoom();
          },
          onWebResourceError: (error) {
            // Ignore subresource failures; only surface main-frame errors.
            if (error.isForMainFrame != true) return;
            setState(() {
              _hasError = true;
              _errorText = error.description;
            });
          },
        ),
      )
      ..loadRequest(Uri.parse(widget.session.url));
  }

  @override
  void dispose() {
    _exitFullscreenSystemUi();
    super.dispose();
  }

  /// Ensures the embedded web client's `localStorage` contains the ZCode JWT
  /// obtained by the native CLI OAuth flow. `onPageStarted` runs before the
  /// document exists, so we verify the write in `onPageFinished` and reload
  /// once if the seed landed in the previous document rather than the live one.
  Future<void> _ensureWebSessionSeeded() async {
    final session = await ZcodeAuthService().loadSession();
    if (session == null || session.jwt.isEmpty) return;
    final script = buildWebSessionSeedScript(session);
    try {
      final hasSession = await _controller.runJavaScriptReturningResult(
        '!!localStorage.getItem(${jsonEncode('oauth:browser_session')}) && '
        '!!localStorage.getItem("zcodejwttoken")',
      );
      if (hasSession != 'true' && hasSession != true) {
        await _controller.runJavaScript(script);
        debugPrint('[webview] seeded web session on page finish');
        if (!_webSessionReloaded) {
          _webSessionReloaded = true;
          await _controller.reload();
          return;
        }
      } else {
        debugPrint('[webview] web session already present');
      }
    } catch (e) {
      debugPrint('[webview] session seed failed: $e');
    }
  }

  /// Persists the session marker cookie on the relay origin using the
  /// platform WebView cookie store (survives WebView restarts on Android/iOS).
  Future<void> _persistSessionCookie() async {
    try {
      final uri = Uri.parse(widget.session.url);
      await WebViewCookieManager().setCookie(
        WebViewCookie(
          name: 'zcode_remote_mobile_session',
          value: widget.session.sid,
          domain: uri.host,
          path: '/',
        ),
      );
    } catch (_) {
      // Cookie store unavailable on this platform; WebView still uses its
      // native persistent cookie jar by default.
    }
  }

  /// Injects `localStorage['zcode-theme']` on a blank page before the
  /// session URL loads so the web app never flashes a light background.
  Future<void> _injectThemeBeforeLoad() async {
    final theme = Theme.of(context).brightness == Brightness.dark
        ? 'zai-dark'
        : 'zai-light';
    await _controller.runJavaScript(
      "try{localStorage.setItem('zcode-theme',${jsonEncode(theme)});}catch(e){}",
    );
  }

  /// Syncs the web theme with the app's [ThemeController] preference.
  Future<void> _injectThemePreference() async {
    final brightness = Theme.of(context).brightness;
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(ThemeController.storageKey);
    final dark = raw == 'dark' ||
        raw == 'zai-dark' ||
        ((raw == null || raw == 'system') && brightness == Brightness.dark);
    final theme = dark ? 'zai-dark' : 'zai-light';
    await _controller.runJavaScript(
      "try{localStorage.setItem('zcode-theme',${jsonEncode(theme)});"
      "document.documentElement.setAttribute('data-theme',${jsonEncode(theme)});}catch(e){}",
    );
  }

  /// Enables browser-native pinch-to-zoom (Viewport meta user-scalable=yes)
  /// when the user opts in from the toolbar.
  Future<void> _enablePinchZoom() async {
    await _controller.runJavaScript(
      'var m=document.querySelector("meta[name=viewport]");'
      'if(m){m.setAttribute("content",'
      '"width=device-width, initial-scale=1.0, maximum-scale=5.0, user-scalable=yes");}',
    );
  }

  void _togglePinchZoom() {
    setState(() => _pinchZoomEnabled = !_pinchZoomEnabled);
    if (_pinchZoomEnabled) {
      _enablePinchZoom();
    } else {
      _controller.runJavaScript(
        'var m=document.querySelector("meta[name=viewport]");'
        'if(m){m.setAttribute("content",'
        '"width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no");}',
      );
    }
  }

  Future<void> _applyZoom() async {
    // Drive layout zoom via CSS so the whole page scales, not just text.
    await _controller.runJavaScript(
      "document.body.style.zoom='${_zoom.toStringAsFixed(2)}';",
    );
  }

  void _setZoom(double next) {
    setState(() => _zoom = next.clamp(_minZoom, _maxZoom));
    _applyZoom();
  }

  Future<void> _reload() async {
    setState(() {
      _hasError = false;
      _errorText = null;
    });
    await _controller.reload();
  }

  void _toggleFullscreen() {
    setState(() => _isFullscreen = !_isFullscreen);
    if (_isFullscreen) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    } else {
      _exitFullscreenSystemUi();
    }
  }

  void _exitFullscreenSystemUi() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  }

  Future<void> _shareScreenshot() async {
    try {
      final image = await _controller.runJavaScriptReturningResult(
        '(() => { const c = document.createElement("canvas");'
        ' c.width = window.innerWidth; c.height = window.innerHeight;'
        ' return c.toDataURL("image/png"); })()',
      );
      final data = image.toString().replaceAll('"', '');
      final comma = data.indexOf(',');
      if (comma < 0) throw StateError('Invalid screenshot data');
      final bytes = base64.decode(data.substring(comma + 1));
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/zcode_viewer_${DateTime.now().millisecondsSinceEpoch}.png');
      await file.writeAsBytes(bytes);
      if (!mounted) return;
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path)],
          subject: AppLocalizations.of(context).viewerShareScreenshot,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).viewerScreenshotFailed)),
      );
    }
  }

  Future<void> _openExternally() async {
    final uri = Uri.parse(widget.session.url);
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      // In fullscreen, the first back press exits fullscreen instead of the page.
      canPop: !_isFullscreen,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _isFullscreen) _toggleFullscreen();
      },
      child: Scaffold(
        backgroundColor: const Color(0xFF1E1E1E),
        appBar: _isFullscreen ? null : _buildAppBar(context),
        body: SafeArea(
          top: _isFullscreen,
          child: Column(
            children: [
              if (!_isFullscreen && _isLoading)
                LinearProgressIndicator(value: _loadingProgress / 100),
              Expanded(child: _buildBody()),
            ],
          ),
        ),
        floatingActionButton: _isFullscreen ? _buildExitFullscreenFab() : null,
        bottomNavigationBar:
            _isFullscreen ? null : _ViewerToolbar(
              zoom: _zoom,
              onZoomIn: () => _setZoom(_zoom + _zoomStep),
              onZoomOut: () => _setZoom(_zoom - _zoomStep),
              onZoomReset: () => _setZoom(1.0),
              onFullscreen: _toggleFullscreen,
              onRotate: _toggleOrientation,
              onShareScreenshot: _shareScreenshot,
              pinchZoomEnabled: _pinchZoomEnabled,
              onTogglePinchZoom: _togglePinchZoom,
            ),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AppBar(
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.session.displayName,
              style: const TextStyle(fontSize: 16)),
          Text(
            widget.session.shortSid,
            style: TextStyle(
              fontSize: 11,
              color: Theme.of(context).colorScheme.outline,
            ),
          ),
        ],
      ),
      actions: [
        IconButton(
          tooltip: l10n.refreshTooltip,
          icon: const Icon(Icons.refresh_rounded),
          onPressed: _reload,
        ),
        PopupMenuButton<String>(
          onSelected: (value) {
            switch (value) {
              case 'external':
                _openExternally();
              case 'back':
                _controller.goBack();
              case 'forward':
                _controller.goForward();
            }
          },
          itemBuilder: (context) => [
            PopupMenuItem(
              value: 'back',
              child: ListTile(
                leading: const Icon(Icons.arrow_back_rounded),
                title: Text(l10n.backInSession),
                contentPadding: EdgeInsets.zero,
              ),
            ),
            PopupMenuItem(
              value: 'forward',
              child: ListTile(
                leading: const Icon(Icons.arrow_forward_rounded),
                title: Text(l10n.forward),
                contentPadding: EdgeInsets.zero,
              ),
            ),
            PopupMenuItem(
              value: 'external',
              child: ListTile(
                leading: const Icon(Icons.open_in_browser_rounded),
                title: Text(l10n.openInBrowser),
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildBody() {
    if (_hasError) {
      return _ErrorView(
        message: _errorText,
        isLikelyExpired: widget.session.isLikelyExpired,
        onReload: _reload,
        onExternal: _openExternally,
      );
    }
    return WebViewWidget(controller: _controller);
  }

  Widget _buildExitFullscreenFab() {
    return FloatingActionButton.small(
      onPressed: _toggleFullscreen,
      child: const Icon(Icons.fullscreen_exit_rounded),
    );
  }

  void _toggleOrientation() {
    final current = MediaQuery.of(context).orientation;
    if (current == Orientation.portrait) {
      SystemChrome.setPreferredOrientations([
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
    } else {
      SystemChrome.setPreferredOrientations([
        DeviceOrientation.portraitUp,
        DeviceOrientation.portraitDown,
      ]);
    }
  }
}

class _ViewerToolbar extends StatelessWidget {
  const _ViewerToolbar({
    required this.zoom,
    required this.onZoomIn,
    required this.onZoomOut,
    required this.onZoomReset,
    required this.onFullscreen,
    required this.onRotate,
    this.onShareScreenshot,
    required this.pinchZoomEnabled,
    required this.onTogglePinchZoom,
  });

  final double zoom;
  final VoidCallback onZoomIn;
  final VoidCallback onZoomOut;
  final VoidCallback onZoomReset;
  final VoidCallback onFullscreen;
  final VoidCallback onRotate;
  final VoidCallback? onShareScreenshot;
  final bool pinchZoomEnabled;
  final VoidCallback onTogglePinchZoom;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return BottomAppBar(
      height: 60,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          IconButton(
            tooltip: l10n.zoomOutTooltip,
            icon: const Icon(Icons.zoom_out_rounded),
            onPressed: onZoomOut,
          ),
          InkWell(
            onTap: onZoomReset,
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: Text(
                '${(zoom * 100).round()}%',
                style: theme.textTheme.labelLarge,
              ),
            ),
          ),
          IconButton(
            tooltip: l10n.zoomInTooltip,
            icon: const Icon(Icons.zoom_in_rounded),
            onPressed: onZoomIn,
          ),
          IconButton(
            tooltip: l10n.rotateScreenTooltip,
            icon: const Icon(Icons.screen_rotation_rounded),
            onPressed: onRotate,
          ),
          IconButton(
            tooltip: l10n.viewerPinchZoomTooltip,
            icon: Icon(
              Icons.front_hand_rounded,
              color: pinchZoomEnabled ? theme.colorScheme.primary : null,
            ),
            onPressed: onTogglePinchZoom,
          ),
          if (onShareScreenshot != null)
            IconButton(
              tooltip: l10n.viewerShareScreenshot,
              icon: const Icon(Icons.screenshot_rounded),
              onPressed: onShareScreenshot,
            ),
          IconButton(
            tooltip: l10n.fullscreenTooltip,
            icon: const Icon(Icons.fullscreen_rounded),
            onPressed: onFullscreen,
          ),
        ],
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({
    required this.message,
    required this.isLikelyExpired,
    required this.onReload,
    required this.onExternal,
  });

  final String? message;
  final bool isLikelyExpired;
  final VoidCallback onReload;
  final VoidCallback onExternal;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return Container(
      color: theme.colorScheme.surface,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.cloud_off_rounded,
                  size: 64, color: theme.colorScheme.error),
              const SizedBox(height: 16),
              Text(l10n.failedToLoadSession,
                  style: theme.textTheme.titleLarge,
                  textAlign: TextAlign.center),
              const SizedBox(height: 8),
              if (isLikelyExpired)
                Text(
                  l10n.tokenLikelyExpired,
                  style: theme.textTheme.bodyMedium,
                  textAlign: TextAlign.center,
                ),
              if (message != null) ...[
                const SizedBox(height: 12),
                SelectableText.rich(
                  TextSpan(
                    text: message,
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
              const SizedBox(height: 24),
              Wrap(
                spacing: 12,
                alignment: WrapAlignment.center,
                children: [
                  FilledButton.icon(
                    onPressed: onReload,
                    icon: const Icon(Icons.refresh_rounded),
                    label: Text(l10n.retry),
                  ),
                  OutlinedButton.icon(
                    onPressed: onExternal,
                    icon: const Icon(Icons.open_in_browser_rounded),
                    label: Text(l10n.openInBrowserShort),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
