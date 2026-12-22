import 'dart:async';
import '../../widgets/common/picked_image.dart';
import '../../utils/db_errors.dart';
import 'dart:convert';
import 'package:flutter/material.dart';
import '../../models/opening_hours.dart';
import '../../widgets/opening_hours_widgets.dart';
import 'package:flutter/services.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' as gmaps;
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../config/app_colors.dart';
import '../../services/auth_service.dart';
import '../../services/image_service.dart';
import '../../services/places/place_writer.dart';
import 'map_picker.dart';
import '../../l10n/tr.dart';

/// 🏪 شاشەی زیادکردن / دەستکاریکردنی شوێن — Full Pro Edition V7
class AddStoreScreen extends StatefulWidget {
  final Map<String, dynamic>? storeToEdit;

  /// شوێنێکی نوێ کە زانیارییەکانی پێشتر پڕ کراونەتەوە (پێشنیاری هاوڵاتی یان
  /// OpenStreetMap): name, category, type, phone, address, description,
  /// latitude, longitude, source, external_id. دوای تۆمارکردن ئایدی شوێنە
  /// نوێکە دەگەڕێنێتەوە (Navigator.pop(context, id)).
  final Map<String, dynamic>? prefill;

  const AddStoreScreen({super.key, this.storeToEdit, this.prefill});

  @override
  State<AddStoreScreen> createState() => _AddStoreScreenState();
}

class _AddStoreScreenState extends State<AddStoreScreen> {
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _addressController = TextEditingController();
  final _descController = TextEditingController();
  final _vendorCodeController = TextEditingController();

  String? _selectedMainCategory;
  String? _selectedSubCategory;
  String _storeType = 'حکومی';

  List<String> _mainCategories = [];
  List<String> _subCategories = [];

  final List<XFile> _storeImages = [];
  XFile? _logoImage;

  List<String> _existingImages = [];
  String? _existingLogo;

  bool _loading = false;
  bool _gettingLocation = false;

  String _detectedNeighborhood = 'دەستنیشان نەکراوە';
  bool _isLoadingNeighborhood = false;

  double? _latitude;
  double? _longitude;

  /// کاتی کارکردن؛ تەنها ئەگەر بەکارهێنەر دەستکاری کرد دەنێردرێت (ستوونەکە ڕەنگە هێشتا نەبێت)
  OpeningHours? _hours;
  bool _hoursTouched = false;

  @override
  void initState() {
    super.initState();
    if (widget.storeToEdit != null) {
      _nameController.text = widget.storeToEdit!['name'] ?? '';
      _phoneController.text = widget.storeToEdit!['phone'] ?? '';
      _addressController.text = widget.storeToEdit!['address'] ?? '';
      _descController.text = widget.storeToEdit!['description'] ?? '';
      _loadVendorCode();
      _hours = OpeningHours.fromJson(widget.storeToEdit!['opening_hours']);

      _selectedMainCategory = widget.storeToEdit!['category'] ??
          widget.storeToEdit!['sector'];
      _selectedSubCategory = widget.storeToEdit!['sub_category'];
      _storeType = widget.storeToEdit!['type'] ??
          widget.storeToEdit!['ownership_type'] ??
          'حکومی';

      _detectedNeighborhood =
          widget.storeToEdit!['neighborhood_name'] ?? 'دەستنیشان نەکراوە';

      _latitude = double.tryParse(
        widget.storeToEdit!['latitude']?.toString() ?? '',
      );
      _longitude = double.tryParse(
        widget.storeToEdit!['longitude']?.toString() ?? '',
      );

      final oldImages = widget.storeToEdit!['images'];
      if (oldImages is List) {
        _existingImages = List<String>.from(
          oldImages.map((e) => e.toString()).where((e) => e.isNotEmpty),
        );
      }
      if (_existingImages.isEmpty) {
        final singleImage = widget.storeToEdit!['image']?.toString() ?? '';
        if (singleImage.isNotEmpty) {
          _existingImages = [singleImage];
        }
      }

      _existingLogo = widget.storeToEdit!['logo']?.toString();
    } else {
      _generateRandomVendorCode();
      _storeType = 'ناحکومی'; // زۆربەی شوێنە نوێکان ناحکومین
      final p = widget.prefill;
      if (p != null) {
        String str(String k) => '${p[k] ?? ''}'.trim();
        _nameController.text = str('name');
        _phoneController.text = str('phone');
        _addressController.text = str('address');
        _descController.text = str('description');
        if (str('category').isNotEmpty) _selectedMainCategory = str('category');
        if (str('type').isNotEmpty) _storeType = str('type');
        // 🕒 کاتی کارکردن لە OpenStreetMap (ئەگەر هەبێت)
        final osmHours = OpeningHours.fromOsm(p['opening_hours_osm']?.toString());
        if (osmHours != null) {
          _hours = osmHours;
          _hoursTouched = true;
        }
        _latitude = (p['latitude'] as num?)?.toDouble();
        _longitude = (p['longitude'] as num?)?.toDouble();
        if (_latitude != null && _longitude != null) {
          WidgetsBinding.instance.addPostFrameCallback(
            (_) => _detectNeighborhood(_latitude!, _longitude!),
          );
        }
      }
    }
    _fetchCategories();
  }

  /// 🔐 کۆدەکە لە خشتەی dukan_private ـە و تەنها ئەدمین دەیبینێت.
  /// شوێنێکی بێ کۆد، کۆدێکی نوێی بۆ دروست دەکرێت (لەگەڵ «پاشەکەوت» دەچەسپێت).
  Future<void> _loadVendorCode() async {
    if (!AuthSessionManager.isAdmin) return;
    try {
      final row = await Supabase.instance.client
          .from('dukan_private')
          .select('vendor_code')
          .eq('store_id', widget.storeToEdit!['id'])
          .maybeSingle();
      if (!mounted) return;
      final code = '${row?['vendor_code'] ?? ''}';
      setState(() => _vendorCodeController.text =
          code.isNotEmpty ? code : PlaceWriter.generateVendorCode());
    } catch (e) {
      debugPrint('❌ dukan_private: $e');
    }
  }

  void _generateRandomVendorCode() {
    _vendorCodeController.text = PlaceWriter.generateVendorCode();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    _descController.dispose();
    _vendorCodeController.dispose();
    super.dispose();
  }

  Future<void> _fetchCategories() async {
    try {
      final res = await Supabase.instance.client
          .from('main_categories')
          .select('name')
          .order('name');

      final List<dynamic> rawList = res as List;

      if (mounted) {
        setState(() {
          _mainCategories = rawList
              .map((e) => e['name'].toString())
              .toSet()
              .toList();

          // ناوی بەش لە پێشنیار/OSM ڕەنگە کەمێک جیاواز بنووسرابێت (ی/ي، ە/ه، بۆشایی)
          final want = _selectedMainCategory;
          if (want != null && !_mainCategories.contains(want)) {
            final k = AppLang.looseKey(want);
            _selectedMainCategory = _mainCategories
                .where((c) => AppLang.looseKey(c) == k)
                .firstOrNull;
          }
          if (_selectedMainCategory != null &&
              _mainCategories.contains(_selectedMainCategory)) {
            _fetchSubCategories(_selectedMainCategory!);
          }
        });
      }
    } catch (e) {
      debugPrint('❌ Categories error: $e');
    }
  }

  Future<void> _fetchSubCategories(String mainCategory) async {
    try {
      final res = await Supabase.instance.client
          .from('sub_categories')
          .select('name')
          .eq('parent', mainCategory)
          .order('name');

      final List<dynamic> rawList = res as List;

      if (mounted) {
        setState(() {
          _subCategories = rawList
              .map((e) => e['name'].toString())
              .toSet()
              .toList();
          if (_selectedSubCategory != null &&
              !_subCategories.contains(_selectedSubCategory)) {
            _selectedSubCategory = null;
          }
        });
      }
    } catch (e) {
      debugPrint('❌ SubCategories error: $e');
    }
  }

  Future<void> _pickImages() async {
    final picker = ImagePicker();
    final pickedList = await picker.pickMultiImage(imageQuality: 70);
    if (pickedList.isNotEmpty && mounted) {
      setState(() {
        final remainingSlots = 3 - _storeImages.length;
        _storeImages.addAll(pickedList.take(remainingSlots));
      });
    }
  }

  Future<void> _detectNeighborhood(double lat, double lng) async {
    setState(() {
      _isLoadingNeighborhood = true;
      _detectedNeighborhood = 'دەستنیشان دەکرێت...';
    });

    try {
      final response = await Supabase.instance.client.rpc(
          'get_neighborhood_by_location',
          params: {
            'p_longitude': lng,
            'p_latitude': lat,
          });

      setState(() {
        _detectedNeighborhood =
        response != null ? response.toString() : 'گەڕەک نەدۆزرایەوە';
      });
    } catch (e) {
      setState(() {
        _detectedNeighborhood = 'هەڵە لە دۆزینەوە';
      });
    } finally {
      setState(() {
        _isLoadingNeighborhood = false;
      });
    }
  }

  Future<void> _getCurrentLocation() async {
    setState(() => _gettingLocation = true);
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        _showSnackBar(tr('تکایە GPS هەڵبکە ⚠'), const Color(0xFFAD5F1C));
        if (mounted) setState(() => _gettingLocation = false);
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          _showSnackBar(tr('مۆڵەتی لۆکەیشن ڕەتکرایەوە ❌'), const Color(0xFFDC3545));
          if (mounted) setState(() => _gettingLocation = false);
          return;
        }
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
      );

      if (mounted) {
        setState(() {
          _latitude = position.latitude;
          _longitude = position.longitude;
        });
        await _detectNeighborhood(position.latitude, position.longitude);
      }

      _showSnackBar(tr('GPS وەرگیرا ✅'), const Color(0xFF0C8466));
    } catch (e) {
      _showSnackBar(friendlyDbError(e), const Color(0xFFDC3545));
    } finally {
      if (mounted) setState(() => _gettingLocation = false);
    }
  }

  Future<void> _openMapPicker() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => MapPickerScreen(
          initialLat: _latitude,
          initialLng: _longitude,
        ),
      ),
    );

    if (result == null || !mounted) return;

    if (result is Map) {
      final location = result['location'] as gmaps.LatLng?;

      setState(() {
        if (location != null) {
          _latitude = location.latitude;
          _longitude = location.longitude;
        }

        final poiName = result['name']?.toString() ?? '';
        final poiAddress = result['address']?.toString() ?? '';
        final poiPhone = result['phone']?.toString() ?? '';

        if (poiName.isNotEmpty && _nameController.text.trim().isEmpty) {
          _nameController.text = poiName;
        }
        if (poiAddress.isNotEmpty && _addressController.text.trim().isEmpty) {
          _addressController.text = poiAddress;
        }
        if (poiPhone.isNotEmpty && _phoneController.text.trim().isEmpty) {
          _phoneController.text = poiPhone;
        }
      });

      if (location != null) {
        await _detectNeighborhood(location.latitude, location.longitude);
      }

      _showSnackBar(tr('زانیاری شوێنەکە هێنرا ✅'), const Color(0xFF0C8466));
    } else if (result is gmaps.LatLng) {
      setState(() {
        _latitude = result.latitude;
        _longitude = result.longitude;
      });
      await _detectNeighborhood(result.latitude, result.longitude);
      _showSnackBar(tr('شوێن هەڵبژێردرا ✅'), const Color(0xFF0C8466));
    }
  }

  void _showSnackBar(String message, Color color) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(tr(message), style: const TextStyle(fontSize: 12)),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
      ),
    );
  }

  Future<void> _saveStore() async {
    // وێنە تازە بارکراوەکان — ئەگەر پاشەکەوت شکستی هێنا دەسڕێنەوە
    final newImageUrls = <String>[];
    if (_nameController.text.trim().isEmpty) {
      _showSnackBar(tr('ناوی شوێن بنووسە ⚠'), const Color(0xFFAD5F1C));
      return;
    }
    if (_selectedMainCategory == null) {
      _showSnackBar(tr('کەرت هەڵبژێرە ⚠'), const Color(0xFFAD5F1C));
      return;
    }
    if (_addressController.text.trim().isEmpty) {
      _showSnackBar(tr('ناونیشان بنووسە ⚠'), const Color(0xFFAD5F1C));
      return;
    }
    if (_latitude == null || _longitude == null) {
      _showSnackBar(tr('تکایە شوێنەکە دیاری بکە (GPS یان نەخشە) ⚠'), const Color(0xFFAD5F1C));
      return;
    }
    // مۆبایل ئارەزوومەندانەیە (زۆر شوێنی حکومی یان OSM ژمارەیان نییە)؛
    // بێ ئەوە خاوەن شوێن ناتوانێت بە کۆدی نهێنی بچێتە ژوورەوە.

    setState(() => _loading = true);

    try {
      final storeName = _nameController.text.trim();
      final editingId = widget.storeToEdit?['id'];

      final existingStore = await Supabase.instance.client
          .from('dukan')
          .select('id')
          .ilike('name', storeName)
          .neq('id', editingId ?? -1)
          .maybeSingle();

      if (existingStore != null) {
        _showSnackBar(tr('شوێنێک بەم ناوە پێشتر هەیە! ❌'), const Color(0xFFDC3545));
        if (mounted) setState(() => _loading = false);
        return;
      }

      if (_storeImages.isNotEmpty) {
        for (final img in _storeImages) {
          try {
            final url = await ImageCompressionService.uploadImage(img);
            if (url.isNotEmpty) newImageUrls.add(url);
          } catch (e) {
            debugPrint('❌ Image upload error: $e');
          }
        }
      }

      final allImages = [..._existingImages, ...newImageUrls]
          .where((e) => e.isNotEmpty)
          .toList();

      String logoUrl = _existingLogo ?? '';
      if (_logoImage != null) {
        try {
          logoUrl = await ImageCompressionService.uploadImage(_logoImage!);
          newImageUrls.add(logoUrl);
        } catch (e) {
          debugPrint('❌ Logo upload error: $e');
        }
      }

      final geoJsonPoint = jsonEncode({
        "type": "Point",
        "coordinates": [_longitude, _latitude]
      });

      final storeData = <String, dynamic>{
        'name': storeName,
        'phone': _phoneController.text.trim(),
        'address': _addressController.text.trim(),
        'description': _descController.text.trim(),

        'category': _selectedMainCategory,
        'sub_category': _selectedSubCategory,
        'sector': _selectedMainCategory,

        'type': _storeType,
        'ownership_type': _storeType,

        'latitude': _latitude,
        'longitude': _longitude,
        'location': geoJsonPoint,

        'neighborhood_name': _detectedNeighborhood,
        if (_vendorCodeController.text.trim().isNotEmpty)
          'vendor_code': _vendorCodeController.text.trim(),

        'image': allImages.isNotEmpty ? allImages.first : '',
        'images': allImages,
        'logo': logoUrl.isNotEmpty ? logoUrl : null,

        'is_approved': widget.storeToEdit?['is_approved'] ?? false,
        'is_verified': widget.storeToEdit?['is_verified'] ?? false,
        'average_rating': widget.storeToEdit?['average_rating'] ?? 0.0,
        'total_reviews': widget.storeToEdit?['total_reviews'] ?? 0,
        'services': widget.storeToEdit?['services'] ?? <dynamic>[],
      };

      if (_hoursTouched) storeData['opening_hours'] = _hours?.toJson();

      if (editingId == null) {
        storeData['created_at'] = DateTime.now().toIso8601String();
        final p = widget.prefill;
        if (p != null) {
          storeData['source'] = p['source'] ?? 'manual';
          if (p['external_id'] != null) storeData['external_id'] = p['external_id'];
        }
        final created = await Supabase.instance.client
            .from('dukan')
            .insert(storeData)
            .select('id')
            .single();
        _showSnackBar(tr('زیادکرا ✅'), const Color(0xFF0C8466));
        if (mounted && p != null) {
          Navigator.pop(context, (created['id'] as num?)?.toInt());
          return;
        }
      } else {
        expectChanged(await Supabase.instance.client
            .from('dukan')
            .update(storeData)
            .eq('id', editingId)
            .select('id'));
        _showSnackBar(tr('نوێکرایەوە ✅'), const Color(0xFF0C8466));
      }

      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      debugPrint('❌ Save store error: $e');
      unawaited(ImageCompressionService.discard(newImageUrls));
      _showSnackBar(friendlyDbError(e), const Color(0xFFDC3545));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.storeToEdit != null;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Directionality(
      textDirection: AppLang.direction,
      child: Scaffold(
        backgroundColor:
        isDark ? const Color(0xFF0F0F14) : const Color(0xFFF4F6F9),
        appBar: AppBar(
          title: Text(
            tr(isEditing ? 'دەستکاریکردنی شوێن' : 'زیادکردنی شوێن'),
            style: const TextStyle(
              fontWeight: FontWeight.w900,
              fontSize: 16,
            ),
          ),
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          centerTitle: true,
          elevation: 0,
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildImageSection(isDark),
              const SizedBox(height: 12),
              _buildInfoSection(isDark),
              const SizedBox(height: 12),
              _buildLocationSection(isDark),
              const SizedBox(height: 20),
              _buildActionButtons(isEditing),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildImageSection(bool isDark) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1A1A22) : Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            tr('وێنەکان'),
            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 100,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                GestureDetector(
                  onTap: () async {
                    final picked = await ImagePicker().pickImage(
                      source: ImageSource.gallery,
                      imageQuality: 70,
                    );
                    if (picked != null && mounted) {
                      setState(() => _logoImage = picked);
                    }
                  },
                  child: Container(
                    width: 100,
                    height: 100,
                    margin: const EdgeInsets.only(left: 8),
                    decoration: BoxDecoration(
                      color: Colors.purple.shade50,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: Colors.purple.shade200,
                        width: 2,
                      ),
                    ),
                    child: _logoImage != null
                        ? ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: pickedImage(_logoImage!.path,
                        fit: BoxFit.cover,
                      ),
                    )
                        : (_existingLogo != null &&
                        _existingLogo!.isNotEmpty)
                        ? ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.network(
                        _existingLogo!,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) =>
                            _logoPlaceholder(),
                      ),
                    )
                        : _logoPlaceholder(),
                  ),
                ),
                ..._existingImages.asMap().entries.map((entry) {
                  return Container(
                    width: 100,
                    height: 100,
                    margin: const EdgeInsets.only(left: 8),
                    child: Stack(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: Image.network(
                            entry.value,
                            width: 100,
                            height: 100,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => Container(
                              color: Colors.grey.shade200,
                              child: const Icon(
                                Icons.broken_image,
                                color: Colors.grey,
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          top: 4,
                          right: 4,
                          child: GestureDetector(
                            onTap: () => setState(
                                  () => _existingImages.removeAt(entry.key),
                            ),
                            child: Container(
                              padding: const EdgeInsets.all(3),
                              decoration: const BoxDecoration(
                                color: Color(0xFFDC3545),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.close,
                                size: 12,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }),
                ..._storeImages.asMap().entries.map((entry) {
                  return Container(
                    width: 100,
                    height: 100,
                    margin: const EdgeInsets.only(left: 8),
                    child: Stack(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: pickedImage(entry.value.path,
                            width: 100,
                            height: 100,
                            fit: BoxFit.cover,
                          ),
                        ),
                        Positioned(
                          top: 4,
                          right: 4,
                          child: GestureDetector(
                            onTap: () => setState(
                                  () => _storeImages.removeAt(entry.key),
                            ),
                            child: Container(
                              padding: const EdgeInsets.all(3),
                              decoration: const BoxDecoration(
                                color: Color(0xFFDC3545),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.close,
                                size: 12,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }),
                if (_storeImages.length + _existingImages.length < 3)
                  GestureDetector(
                    onTap: _pickImages,
                    child: Container(
                      width: 100,
                      height: 100,
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: AppColors.primary,
                          width: 2,
                        ),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.add_rounded,
                            color: AppColors.primary,
                            size: 30,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            tr('زیادکردن'),
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.primary,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _logoPlaceholder() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(
          Icons.business_rounded,
          color: Colors.purple.shade400,
          size: 28,
        ),
        const SizedBox(height: 2),
        Text(
          tr('لۆگۆ'),
          style: TextStyle(
            fontSize: 12,
            color: Colors.purple.shade700,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  Widget _buildInfoSection(bool isDark) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1A1A22) : Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: _buildDropdown(
                  label: tr('کەرت *'),
                  value: _selectedMainCategory,
                  items: _mainCategories,
                  isDark: isDark,
                  onChanged: (val) {
                    setState(() {
                      _selectedMainCategory = val;
                      _selectedSubCategory = null;
                      _subCategories = [];
                    });
                    if (val != null) _fetchSubCategories(val);
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildDropdown(
                  label: tr('ژێربەش'),
                  value: _selectedSubCategory,
                  items: _subCategories,
                  isDark: isDark,
                  onChanged: (val) =>
                      setState(() => _selectedSubCategory = val),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _buildTypeButton(
                  label: tr('حکومی'),
                  icon: Icons.account_balance_rounded,
                  isSelected: _storeType == 'حکومی',
                  onTap: () => setState(() => _storeType = 'حکومی'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildTypeButton(
                  label: tr('ناحکومی'),
                  icon: Icons.storefront_rounded,
                  isSelected: _storeType == 'ناحکومی',
                  onTap: () => setState(() => _storeType = 'ناحکومی'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _buildTextField(_nameController, 'ناوی شوێن *', isDark: isDark),
          const SizedBox(height: 10),
          _buildTextField(
            _phoneController,
            'مۆبایل (بۆ چوونەژوورەوەی خاوەن شوێن)',
            keyboard: TextInputType.phone,
            isDark: isDark,
          ),
          const SizedBox(height: 10),
          if (_vendorCodeController.text.isNotEmpty) ...[
          TextField(
            controller: _vendorCodeController,
            readOnly: true,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              letterSpacing: 2,
              color: isDark ? const Color(0xFFAD5F1C) : Colors.blue.shade800,
            ),
            decoration: InputDecoration(
              labelText: tr('کۆدی نهێنی (Vendor Code)'),
              labelStyle: TextStyle(
                color: isDark ? Colors.amber.shade200 : Colors.blue.shade800,
                fontWeight: FontWeight.bold,
              ),
              prefixIcon: Icon(Icons.vpn_key_rounded,
                  color: isDark ? const Color(0xFFAD5F1C) : Colors.blue.shade800),
              suffixIcon: IconButton(
                icon: const Icon(Icons.copy_rounded, size: 20),
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: _vendorCodeController.text));
                  _showSnackBar(tr('کۆدەکە کۆپی کرا ✅'), const Color(0xFF0C8466));
                },
                tooltip: tr('کۆپیکردن'),
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              filled: true,
              fillColor: isDark
                  ? const Color(0xFFAD5F1C).withValues(alpha: 0.1)
                  : Colors.blue.shade50,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 14,
              ),
              isDense: true,
            ),
          ),
          const SizedBox(height: 10),
          ],
          _buildTextField(_addressController, 'ناونیشان *', isDark: isDark),
          const SizedBox(height: 10),
          _buildTextField(
            _descController,
            'وەسف',
            maxLines: 3,
            isDark: isDark,
          ),
          const SizedBox(height: 14),
          OpeningHoursEditor(
            initial: _hours,
            onChanged: (h) {
              _hours = h;
              _hoursTouched = true;
            },
          ),
        ],
      ),
    );
  }

  Widget _buildLocationSection(bool isDark) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1A1A22) : Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: _buildLocationButton(
                  icon: Icons.my_location_rounded,
                  label:
                  _latitude != null ? tr('GPS وەرگیرا ✓') : tr('وەرگرتنی GPS'),
                  color:
                  _latitude != null ? const Color(0xFF0C8466) : AppColors.primary,
                  isLoading: _gettingLocation,
                  onTap: _gettingLocation ? null : _getCurrentLocation,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildLocationButton(
                  icon: Icons.map_rounded,
                  label: tr('نەخشە'),
                  color: const Color(0xFF1976D2),
                  onTap: _openMapPicker,
                ),
              ),
            ],
          ),
          if (_latitude != null && _longitude != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.green.shade50,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.green.shade200),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.check_circle_rounded,
                    color: Color(0xFF0C8466),
                    size: 16,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '${_latitude!.toStringAsFixed(5)}, ${_longitude!.toStringAsFixed(5)}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0C8466),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: isDark ? Colors.grey.shade900 : Colors.grey.shade100,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isDark ? Colors.grey.shade800 : Colors.grey.shade300,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.location_city_rounded,
                      color: isDark ? Colors.grey.shade500 : Colors.grey.shade600,
                      size: 24,
                    ),
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tr('گەڕەک'),
                          style: TextStyle(
                            fontSize: 12,
                            color: isDark ? Colors.grey.shade600 : Colors.grey.shade600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        _isLoadingNeighborhood
                            ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                            : Text(
                          tr(_detectedNeighborhood),
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: isDark ? Colors.white : Colors.black87,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButtons(bool isEditing) {
    if (_loading) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(20),
          child: CircularProgressIndicator(color: AppColors.primary),
        ),
      );
    }

    return Row(
      children: [
        Expanded(
          child: SizedBox(
            height: 50,
            child: OutlinedButton(
              onPressed: () => Navigator.pop(context),
              style: OutlinedButton.styleFrom(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                side: BorderSide(color: Colors.grey.shade400),
              ),
              child: Text(
                tr('پاشگەزبوونەوە'),
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          flex: 2,
          child: SizedBox(
            height: 50,
            child: ElevatedButton.icon(
              onPressed: _saveStore,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: Icon(
                isEditing ? Icons.save_rounded : Icons.add_circle_rounded,
              ),
              label: Text(
                tr(isEditing ? 'نوێکردنەوە' : 'تۆمارکردن'),
                style: const TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 14,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTextField(
      TextEditingController controller,
      String label, {
        int maxLines = 1,
        TextInputType? keyboard,
        required bool isDark,
      }) {
    return TextField(
      controller: controller,
      maxLines: maxLines,
      keyboardType: keyboard,
      style: TextStyle(
        fontSize: 13,
        color: isDark ? Colors.white : Colors.black87,
      ),
      decoration: InputDecoration(
        labelText: tr(label),
        labelStyle: TextStyle(
          color: isDark ? Colors.white54 : Colors.grey.shade700,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        filled: true,
        fillColor: isDark ? const Color(0xFF0F0F14) : Colors.grey.shade50,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 14,
        ),
        isDense: true,
      ),
    );
  }

  Widget _buildDropdown({
    required String label,
    required String? value,
    required List<String> items,
    required bool isDark,
    required Function(String?) onChanged,
  }) {
    // بەهایەک کە لە لیستەکەدا نییە (بۆ نموونە پێش بارکردنی بەشەکان) dropdown
    // تێکدەدات؛ key دوای بارکردنی لیستەکە دووبارە دروستی دەکاتەوە
    return DropdownButtonFormField<String>(
      key: ValueKey('$label/${items.length}'),
      initialValue: items.contains(value) ? value : null,
      isExpanded: true,
      hint: Text(
        tr('هەڵبژێرە'),
        style: TextStyle(
          fontSize: 12,
          color: isDark ? Colors.white54 : Colors.grey.shade600,
        ),
      ),
      items: items.map((item) {
        return DropdownMenuItem(
          value: item,
          child: Text(
            tr(item),
            style: const TextStyle(fontSize: 12),
            overflow: TextOverflow.ellipsis,
          ),
        );
      }).toList(),
      onChanged: onChanged,
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(
          fontSize: 12,
          color: isDark ? Colors.white54 : Colors.grey.shade700,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        filled: true,
        fillColor: isDark ? const Color(0xFF0F0F14) : Colors.grey.shade50,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 8,
          vertical: 12,
        ),
      ),
    );
  }

  Widget _buildTypeButton({
    required String label,
    required IconData icon,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: isSelected ? AppColors.primary : Colors.grey.shade100,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected ? AppColors.primary : Colors.grey.shade300,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                color: isSelected ? Colors.white : Colors.grey.shade700,
                size: 16,
              ),
              const SizedBox(width: 6),
              Text(
                tr(label),
                style: TextStyle(
                  color: isSelected ? Colors.white : Colors.grey.shade700,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLocationButton({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback? onTap,
    bool isLoading = false,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: color.withValues(alpha: 0.3),
              width: 1.5,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (isLoading)
                SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: color,
                  ),
                )
              else
                Icon(icon, color: color, size: 18),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  tr(label),
                  style: TextStyle(
                    color: color,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}