import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' as gmaps;

import '../../../core/config/app_config.dart';
import '../../../core/constants/app_sizes.dart';
import '../../../core/models/route_plan.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/error_view.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/status_pill.dart';
import '../providers/safe_route_providers.dart';

/// Plans a route from the current location to a destination and ranks the options by
/// the backend safety score.
///
/// The map is only rendered when a Google Maps key is configured; otherwise an explicit
/// text fallback is shown — the screen never pretends a map is available.
class RoutePlanScreen extends ConsumerStatefulWidget {
  const RoutePlanScreen({super.key});

  @override
  ConsumerState<RoutePlanScreen> createState() => _RoutePlanScreenState();
}

class _RoutePlanScreenState extends ConsumerState<RoutePlanScreen> {
  final _destLabel = TextEditingController();
  final _destLat = TextEditingController();
  final _destLng = TextEditingController();
  bool _loading = false;
  String? _error;
  RoutePlan? _plan;
  int _selectedRoute = 0;

  @override
  void dispose() {
    _destLabel.dispose();
    _destLat.dispose();
    _destLng.dispose();
    super.dispose();
  }

  Future<void> _planRoute() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final destLat = double.tryParse(_destLat.text.trim());
      final destLng = double.tryParse(_destLng.text.trim());
      if (destLat == null || destLng == null) {
        setState(() {
          _loading = false;
          _error = 'Enter the destination latitude and longitude.';
        });
        return;
      }
      final location = await ref.read(locationServiceProvider).getCurrentFix();
      if (!location.hasFix) {
        setState(() {
          _loading = false;
          _error = location.message ?? 'Could not get your current location.';
        });
        return;
      }
      final fix = location.fix!;
      final plan = await ref.read(safeRouteRepositoryProvider).plan(
            originLat: fix.latitude,
            originLng: fix.longitude,
            destLat: destLat,
            destLng: destLng,
            destLabel: _destLabel.text.trim().isEmpty ? null : _destLabel.text.trim(),
          );
      setState(() {
        _plan = plan;
        _selectedRoute = 0;
      });
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    } catch (e) {
      setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final plan = _plan;
    return Scaffold(
      appBar: AppBar(title: const Text('Safe routes')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSizes.gutter),
          children: [
            const SectionHeader(
              title: 'Plan a route',
              subtitle: 'Options are scored by the backend risk engine',
            ),
            AppCard(
              child: Column(
                children: [
                  TextField(
                    controller: _destLabel,
                    decoration: const InputDecoration(
                      labelText: 'Destination name (optional)',
                      prefixIcon: Icon(Icons.place_outlined),
                    ),
                  ),
                  const SizedBox(height: AppSizes.gapMd),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _destLat,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true, signed: true),
                          decoration: const InputDecoration(labelText: 'Dest latitude'),
                        ),
                      ),
                      const SizedBox(width: AppSizes.gapMd),
                      Expanded(
                        child: TextField(
                          controller: _destLng,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true, signed: true),
                          decoration: const InputDecoration(labelText: 'Dest longitude'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSizes.gapSm),
                  Text(
                    'Your current location is used as the origin. Enter the destination '
                    'coordinates manually — typing an address needs a geocoding key.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: AppSizes.gapMd),
                  PrimaryButton(
                    label: 'Plan route',
                    icon: Icons.alt_route,
                    loading: _loading,
                    onPressed: _planRoute,
                  ),
                ],
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: AppSizes.gapLg),
              ErrorView(message: _error!, onRetry: _planRoute),
            ],
            if (plan != null) ...[
              const SizedBox(height: AppSizes.gapXl),
              if (plan.providerMessage != null)
                _ProviderNotice(message: plan.providerMessage!),
              const SizedBox(height: AppSizes.gapLg),
              _RouteMap(plan: plan, selected: _selectedRoute),
              const SizedBox(height: AppSizes.gapLg),
              const SectionHeader(title: 'Route options'),
              for (var i = 0; i < plan.routes.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSizes.gapMd),
                  child: _RouteCard(
                    option: plan.routes[i],
                    selected: i == _selectedRoute,
                    onTap: () => setState(() => _selectedRoute = i),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ProviderNotice extends StatelessWidget {
  const _ProviderNotice({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      borderColor: theme.colorScheme.secondary.withValues(alpha: 0.4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline, color: theme.colorScheme.secondary),
          const SizedBox(width: AppSizes.gapMd),
          Expanded(child: Text(message, style: theme.textTheme.bodySmall)),
        ],
      ),
    );
  }
}

class _RouteMap extends StatelessWidget {
  const _RouteMap({required this.plan, required this.selected});

  final RoutePlan plan;
  final int selected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (!AppConfig.isMapsConfigured) {
      return AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.map_outlined, color: theme.colorScheme.onSurface),
                const SizedBox(width: AppSizes.gapSm),
                Text('Map not available', style: theme.textTheme.titleSmall),
              ],
            ),
            const SizedBox(height: AppSizes.gapSm),
            Text(
              'Google Maps is not configured for this build. The route is still planned '
              'and the coordinates are listed below.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: AppSizes.gapMd),
            Text(
              'Origin: ${plan.origin.latitude.toStringAsFixed(4)}, '
              '${plan.origin.longitude.toStringAsFixed(4)}',
              style: theme.textTheme.bodySmall,
            ),
            Text(
              'Destination: ${plan.destination.latitude.toStringAsFixed(4)}, '
              '${plan.destination.longitude.toStringAsFixed(4)}',
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      );
    }

    final option = plan.routes.isNotEmpty && selected < plan.routes.length
        ? plan.routes[selected]
        : null;
    final points = _decodePolyline(option?.polyline ?? '');
    final origin = gmaps.LatLng(plan.origin.latitude, plan.origin.longitude);
    final dest = gmaps.LatLng(plan.destination.latitude, plan.destination.longitude);

    return ClipRRect(
      borderRadius: BorderRadius.circular(AppSizes.radiusMd),
      child: SizedBox(
        height: 240,
        child: gmaps.GoogleMap(
          initialCameraPosition: gmaps.CameraPosition(target: origin, zoom: 12),
          markers: {
            gmaps.Marker(markerId: const gmaps.MarkerId('origin'), position: origin),
            gmaps.Marker(markerId: const gmaps.MarkerId('dest'), position: dest),
          },
          polylines: points.isEmpty
              ? {}
              : {
                  gmaps.Polyline(
                    polylineId: const gmaps.PolylineId('route'),
                    points: points,
                    width: 5,
                    color: theme.colorScheme.primary,
                  ),
                },
        ),
      ),
    );
  }
}

class _RouteCard extends StatelessWidget {
  const _RouteCard({required this.option, required this.selected, required this.onTap});

  final RouteOption option;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final distanceKm =
        option.distanceMeters == null ? '—' : '${(option.distanceMeters! / 1000).toStringAsFixed(1)} km';
    final minutes =
        option.durationSeconds == null ? '—' : '${(option.durationSeconds! / 60).round()} min';
    return AppCard(
      onTap: onTap,
      borderColor: selected ? theme.colorScheme.primary : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(option.summary, style: theme.textTheme.titleSmall),
              ),
              StatusPill(
                label: '${option.safetyScore}/100',
                tone: _scoreTone(option.safetyScore),
                dense: true,
              ),
            ],
          ),
          const SizedBox(height: AppSizes.gapXs),
          Text('$distanceKm • $minutes • risk ${option.riskLevel}',
              style: theme.textTheme.bodySmall),
          if (option.riskExplanation.isNotEmpty) ...[
            const SizedBox(height: AppSizes.gapSm),
            Text(option.riskExplanation, style: theme.textTheme.bodySmall),
          ],
          if (selected) ...[
            const SizedBox(height: AppSizes.gapSm),
            StatusPill(label: 'Selected', tone: PillTone.info, dense: true),
          ],
        ],
      ),
    );
  }

  static PillTone _scoreTone(int score) {
    if (score >= 75) return PillTone.success;
    if (score >= 50) return PillTone.warning;
    return PillTone.danger;
  }
}

/// Decodes a Google encoded polyline into map points.
List<gmaps.LatLng> _decodePolyline(String encoded) {
  if (encoded.isEmpty) return const [];
  final points = <gmaps.LatLng>[];
  var index = 0;
  var lat = 0;
  var lng = 0;
  while (index < encoded.length) {
    int shift = 0;
    int result = 0;
    int b;
    do {
      b = encoded.codeUnitAt(index++) - 63;
      result |= (b & 0x1f) << shift;
      shift += 5;
    } while (b >= 0x20);
    lat += (result & 1) != 0 ? ~(result >> 1) : (result >> 1);

    shift = 0;
    result = 0;
    do {
      b = encoded.codeUnitAt(index++) - 63;
      result |= (b & 0x1f) << shift;
      shift += 5;
    } while (b >= 0x20);
    lng += (result & 1) != 0 ? ~(result >> 1) : (result >> 1);

    points.add(gmaps.LatLng(lat / 1e5, lng / 1e5));
  }
  return points;
}
