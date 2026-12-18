import 'dart:typed_data';

import 'package:flutter/material.dart';
import '../../core/market.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';
import '../../core/theme/app_colors.dart';
import '../../core/models/models.dart';
import '../../core/mock/mock_data.dart';
import '../../core/providers/providers.dart';
import '../../core/widgets/widgets.dart';

class SellScreen extends ConsumerStatefulWidget {
  const SellScreen({super.key});

  @override
  ConsumerState<SellScreen> createState() => _SellScreenState();
}

class _SellScreenState extends ConsumerState<SellScreen> {
  int _currentStep = 0;

  // Step 1: Details
  String _selectedBrand = 'BMW';
  final TextEditingController _modelController = TextEditingController(
    text: '320d',
  );
  int _selectedYear = 2021;
  final TextEditingController _mileageController = TextEditingController(
    text: '68000',
  );
  String _selectedFuel = 'Diesel';
  String _selectedTransmission = 'Automatic';
  String _selectedBody = 'Sedan';
  final TextEditingController _powerController = TextEditingController(
    text: '140',
  );
  String _condition = 'Excellent';

  // Step 2: Pricing / Type
  SaleType _saleType = SaleType.fixedPrice;
  final TextEditingController _priceController = TextEditingController(
    text: '28500',
  );
  bool _isNegotiable = true;
  final TextEditingController _startingBidController = TextEditingController(
    text: '18000',
  );
  final TextEditingController _reservePriceController = TextEditingController(
    text: '25000',
  );
  int _auctionDurationDays = 7;
  double _minIncrement = 250;

  // Step 3: Photos & Info
  final TextEditingController _descController = TextEditingController(
    text:
        'Full service history at authorized dealership. Non-smoker, clean interior, accident-free.',
  );
  final TextEditingController _locationController = TextEditingController(
    text: 'Vilnius, Lithuania',
  );

  // Real captured/uploaded photos (camera or gallery).
  final List<Uint8List> _photos = [];
  final ImagePicker _picker = ImagePicker();
  bool _pickingPhoto = false;

  @override
  void dispose() {
    _modelController.dispose();
    _mileageController.dispose();
    _powerController.dispose();
    _priceController.dispose();
    _startingBidController.dispose();
    _reservePriceController.dispose();
    _descController.dispose();
    _locationController.dispose();
    super.dispose();
  }

  void _nextStep() {
    if (_currentStep < 3) {
      setState(() => _currentStep++);
    } else {
      _publishListing();
    }
  }

  void _previousStep() {
    if (_currentStep > 0) {
      setState(() => _currentStep--);
    }
  }

  Future<void> _addPhoto(ImageSource source) async {
    if (_pickingPhoto) return;
    _pickingPhoto = true;
    try {
      if (source == ImageSource.gallery) {
        final files = await _picker.pickMultiImage(imageQuality: 70);
        for (final f in files) {
          _photos.add(await f.readAsBytes());
        }
      } else {
        final file = await _picker.pickImage(
          source: ImageSource.camera,
          imageQuality: 70,
        );
        if (file != null) _photos.add(await file.readAsBytes());
      }
      if (mounted) setState(() {});
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Could not add photo: $e')));
      }
    } finally {
      _pickingPhoto = false;
    }
  }

  void _showPhotoSourceSheet() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 8),
            ListTile(
              leading: const Icon(
                Icons.photo_camera_outlined,
                color: AppColors.accent,
              ),
              title: Text(
                'Take a photo',
                style: GoogleFonts.inter(fontWeight: FontWeight.w600),
              ),
              subtitle: const Text('Use the camera'),
              onTap: () {
                Navigator.pop(ctx);
                _addPhoto(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(
                Icons.photo_library_outlined,
                color: AppColors.primary,
              ),
              title: Text(
                'Upload from gallery',
                style: GoogleFonts.inter(fontWeight: FontWeight.w600),
              ),
              subtitle: const Text('Pick one or more photos'),
              onTap: () {
                Navigator.pop(ctx);
                _addPhoto(ImageSource.gallery);
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  double _parseNum(String s) =>
      double.tryParse(s.replaceAll(RegExp(r'[^0-9.]'), '')) ?? 0;

  Vehicle _buildListing() {
    final isAuction = _saleType == SaleType.auction;
    final startingBid = _parseNum(_startingBidController.text);
    final reserve = _parseNum(_reservePriceController.text);
    return Vehicle(
      id: 'u_${DateTime.now().millisecondsSinceEpoch}',
      brand: _selectedBrand,
      model: _modelController.text.trim().isEmpty
          ? 'Vehicle'
          : _modelController.text.trim(),
      year: _selectedYear,
      price: isAuction ? startingBid : _parseNum(_priceController.text),
      mileage:
          int.tryParse(
            _mileageController.text.replaceAll(RegExp(r'[^0-9]'), ''),
          ) ??
          0,
      fuelType: _selectedFuel,
      transmission: _selectedTransmission,
      engine: '${_powerController.text} kW',
      power:
          int.tryParse(
            _powerController.text.replaceAll(RegExp(r'[^0-9]'), ''),
          ) ??
          0,
      bodyType: _selectedBody,
      color: 'Unspecified',
      location: _locationController.text.trim(),
      description: _descController.text.trim(),
      images: const [],
      condition: VehicleCondition(
        exterior: _condition,
        interior: _condition,
        engine: _condition,
        tyres: '90%',
        accidentHistory: 'None reported',
      ),
      saleType: _saleType,
      seller: Seller(
        id: 'me',
        name: 'You',
        rating: 5.0,
        memberSince: DateTime.now().year,
        isVerified: false,
      ),
      photos: List<Uint8List>.of(_photos),
      isUserListing: true,
      currentBid: isAuction ? startingBid : null,
      bidCount: isAuction ? 0 : null,
      auctionEndTime: isAuction
          ? DateTime.now().add(Duration(days: _auctionDurationDays))
          : null,
      minimumIncrement: isAuction ? _minIncrement : null,
      reservePrice: isAuction && reserve > 0 ? reserve : null,
      reserveMet: isAuction ? false : null,
      bidHistory: isAuction ? const <BidEntry>[] : null,
    );
  }

  bool publishing = false;
  final String _draftId = const Uuid().v4();
  Future<void> _publishListing() async {
    if (publishing) return;
    final listing = _buildListing();
    final c = ref.read(marketClient);
    if (c != null && c.auth.currentUser == null) {
      context.push('/login');
      return;
    }
    if (listing.price <= 0 ||
        !listing.price.isFinite ||
        _modelController.text.trim().isEmpty ||
        listing.location.isEmpty ||
        listing.brand.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enter brand, model, location and a positive price.'),
        ),
      );
      return;
    }
    setState(() => publishing = true);
    try {
      if (c != null) {
        await publish(c, listing, _auctionDurationDays, _draftId);
        if (mounted) ref.invalidate(listingsFeed);
      } else if (!ref.read(bidRepositoryProvider).isShared) {
        ref.read(vehiclesProvider.notifier).addListing(listing);
        if (listing.isAuction) {
          await ref.read(bidRepositoryProvider).seed([listing]);
        }
      } else {
        throw const FormatException('Online listings are unavailable.');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              e is FormatException
                  ? e.message
                  : 'Could not publish. Check your connection and listing details.',
            ),
          ),
        );
      }
      return;
    } finally {
      if (mounted) setState(() => publishing = false);
    }
    if (!mounted) return;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.successLight,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.check_circle_outline,
                size: 52,
                color: AppColors.success,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              c == null ? 'Demo listing added' : 'Listing Published!',
              style: GoogleFonts.inter(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: AppColors.primary,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              c == null
                  ? 'Only visible in this session.'
                  : 'Your $_selectedBrand ${_modelController.text} is now live on Auto Cell marketplace.',
              style: GoogleFonts.inter(
                fontSize: 13,
                color: AppColors.textSecondary,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () {
                      Navigator.pop(ctx);
                      context.go('/home');
                    },
                    child: const Text('Home'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.pop(ctx);
                      context.push('/my-listings');
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                    ),
                    child: const Text('My Listings'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.backgroundLight,
      appBar: AppBar(
        title: Text(
          'Sell Your Vehicle',
          style: GoogleFonts.inter(fontWeight: FontWeight.w700),
        ),
      ),
      body: Column(
        children: [
          // Step Progress Bar
          Container(
            color: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Step ${_currentStep + 1} of 4: ${_getStepTitle(_currentStep)}',
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.primary,
                      ),
                    ),
                    Text(
                      '${((_currentStep + 1) * 25)}%',
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.accent,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: (_currentStep + 1) / 4,
                    minHeight: 6,
                    backgroundColor: AppColors.borderLight,
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      AppColors.accent,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Main Step Content
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: _buildStepContent(),
            ),
          ),

          // Bottom Navigation Buttons
          Container(
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 12,
              bottom: 12 + MediaQuery.of(context).viewPadding.bottom,
            ),
            decoration: BoxDecoration(
              color: Colors.white,
              border: const Border(top: BorderSide(color: AppColors.border)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 8,
                  offset: const Offset(0, -2),
                ),
              ],
            ),
            child: Row(
              children: [
                if (_currentStep > 0)
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _previousStep,
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      child: const Text('Back'),
                    ),
                  ),
                if (_currentStep > 0) const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: ElevatedButton(
                    onPressed: publishing ? null : _nextStep,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _currentStep == 3
                          ? AppColors.accent
                          : AppColors.primary,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    child: Text(
                      publishing
                          ? 'Publishing…'
                          : _currentStep == 3
                          ? 'Publish Listing'
                          : 'Next Step',
                      style: const TextStyle(fontWeight: FontWeight.w600),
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

  String _getStepTitle(int step) {
    switch (step) {
      case 0:
        return 'Vehicle Details';
      case 1:
        return 'Pricing & Listing Type';
      case 2:
        return 'Photos & Description';
      case 3:
        return 'Review & Confirm';
      default:
        return '';
    }
  }

  Widget _buildStepContent() {
    switch (_currentStep) {
      case 0:
        return _buildStep1Details();
      case 1:
        return _buildStep2Pricing();
      case 2:
        return _buildStep3Photos();
      case 3:
        return _buildStep4Review();
      default:
        return const SizedBox();
    }
  }

  // ===============================
  // STEP 1: Details
  // ===============================
  Widget _buildStep1Details() {
    final brands = MockData.brands.map((b) => b.name).toList();
    final fuelTypes = ['Petrol', 'Diesel', 'Hybrid', 'Electric'];
    final transmissions = ['Automatic', 'Manual'];
    final bodyTypes = ['Sedan', 'SUV', 'Estate', 'Coupe', 'Hatchback'];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _formSectionTitle('Make & Model'),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.border),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: _selectedBrand,
              isExpanded: true,
              items: brands
                  .map((b) => DropdownMenuItem(value: b, child: Text(b)))
                  .toList(),
              onChanged: (val) {
                if (val != null) setState(() => _selectedBrand = val);
              },
            ),
          ),
        ),
        const SizedBox(height: 12),
        AutoCellTextField(
          label: 'Model & Variant',
          hint: 'e.g. 320d M Sport',
          controller: _modelController,
        ),
        const SizedBox(height: 16),

        _formSectionTitle('Year & Mileage'),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<int>(
                    value: _selectedYear,
                    isExpanded: true,
                    items: List.generate(20, (i) => 2025 - i)
                        .map(
                          (yr) =>
                              DropdownMenuItem(value: yr, child: Text('$yr')),
                        )
                        .toList(),
                    onChanged: (val) {
                      if (val != null) setState(() => _selectedYear = val);
                    },
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: AutoCellTextField(
                hint: 'Mileage in km',
                controller: _mileageController,
                keyboardType: TextInputType.number,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),

        _formSectionTitle('Technical Specifications'),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _selectorDropdown(
                label: 'Fuel Type',
                value: _selectedFuel,
                items: fuelTypes,
                onChanged: (v) => setState(() => _selectedFuel = v!),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _selectorDropdown(
                label: 'Transmission',
                value: _selectedTransmission,
                items: transmissions,
                onChanged: (v) => setState(() => _selectedTransmission = v!),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _selectorDropdown(
                label: 'Body Type',
                value: _selectedBody,
                items: bodyTypes,
                onChanged: (v) => setState(() => _selectedBody = v!),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: AutoCellTextField(
                label: 'Power (kW)',
                hint: 'e.g. 140',
                controller: _powerController,
                keyboardType: TextInputType.number,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),

        _formSectionTitle('Condition Assessment'),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          children: ['Pristine', 'Excellent', 'Good', 'Fair'].map((c) {
            final isSel = _condition == c;
            return ChoiceChip(
              label: Text(c),
              selected: isSel,
              selectedColor: AppColors.accent.withValues(alpha: 0.15),
              onSelected: (_) => setState(() => _condition = c),
            );
          }).toList(),
        ),
      ],
    );
  }

  // ===============================
  // STEP 2: Pricing & Type
  // ===============================
  Widget _buildStep2Pricing() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _formSectionTitle('Sale Format'),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: GestureDetector(
                onTap: () => setState(() => _saleType = SaleType.fixedPrice),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: _saleType == SaleType.fixedPrice
                        ? Colors.white
                        : AppColors.backgroundLight,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: _saleType == SaleType.fixedPrice
                          ? AppColors.accent
                          : AppColors.border,
                      width: _saleType == SaleType.fixedPrice ? 2 : 1,
                    ),
                  ),
                  child: Column(
                    children: [
                      Icon(
                        Icons.sell_outlined,
                        size: 32,
                        color: _saleType == SaleType.fixedPrice
                            ? AppColors.accent
                            : AppColors.textTertiary,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Fixed Price',
                        style: GoogleFonts.inter(
                          fontWeight: FontWeight.w700,
                          color: _saleType == SaleType.fixedPrice
                              ? AppColors.primary
                              : AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Standard direct sale with or without negotiation',
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          color: AppColors.textTertiary,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: GestureDetector(
                onTap: () => setState(() => _saleType = SaleType.auction),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: _saleType == SaleType.auction
                        ? Colors.white
                        : AppColors.backgroundLight,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: _saleType == SaleType.auction
                          ? AppColors.auction
                          : AppColors.border,
                      width: _saleType == SaleType.auction ? 2 : 1,
                    ),
                  ),
                  child: Column(
                    children: [
                      Icon(
                        Icons.gavel_outlined,
                        size: 32,
                        color: _saleType == SaleType.auction
                            ? AppColors.auction
                            : AppColors.textTertiary,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Live Auction',
                        style: GoogleFonts.inter(
                          fontWeight: FontWeight.w700,
                          color: _saleType == SaleType.auction
                              ? AppColors.primary
                              : AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Competitive bidding with countdown & reserve price',
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          color: AppColors.textTertiary,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),

        if (_saleType == SaleType.fixedPrice) ...[
          _formSectionTitle('Pricing'),
          const SizedBox(height: 12),
          AutoCellTextField(
            label: 'Asking Price (€)',
            hint: 'e.g. 28,500',
            controller: _priceController,
            keyboardType: TextInputType.number,
            prefixIcon: const Icon(Icons.euro, color: AppColors.primary),
          ),
          const SizedBox(height: 16),
          SwitchListTile(
            title: Text(
              'Price Negotiable',
              style: GoogleFonts.inter(
                fontWeight: FontWeight.w600,
                fontSize: 14,
              ),
            ),
            subtitle: Text(
              'Allow buyers to send offers below your asking price',
              style: GoogleFonts.inter(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
            value: _isNegotiable,
            activeColor: AppColors.accent,
            onChanged: (val) => setState(() => _isNegotiable = val),
          ),
        ] else ...[
          _formSectionTitle('Auction Configuration'),
          const SizedBox(height: 12),
          AutoCellTextField(
            label: 'Starting Bid (€)',
            hint: 'e.g. 18,000',
            controller: _startingBidController,
            keyboardType: TextInputType.number,
            prefixIcon: const Icon(Icons.gavel, color: AppColors.auction),
          ),
          const SizedBox(height: 12),
          AutoCellTextField(
            label: 'Reserve Price (€) [Optional]',
            hint: 'e.g. 25,000',
            controller: _reservePriceController,
            keyboardType: TextInputType.number,
            prefixIcon: const Icon(
              Icons.lock_outline,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Auction Duration',
            style: GoogleFonts.inter(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [3, 5, 7, 10].map((days) {
              final isSel = _auctionDurationDays == days;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text('$days Days'),
                  selected: isSel,
                  selectedColor: AppColors.auction.withValues(alpha: 0.15),
                  onSelected: (_) =>
                      setState(() => _auctionDurationDays = days),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 16),
          Text(
            'Minimum Bid Increment',
            style: GoogleFonts.inter(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [50.0, 100.0, 250.0, 500.0].map((increment) {
              final isSel = _minIncrement == increment;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text('€${increment.toInt()}'),
                  selected: isSel,
                  selectedColor: AppColors.auction.withValues(alpha: 0.15),
                  onSelected: (_) => setState(() => _minIncrement = increment),
                ),
              );
            }).toList(),
          ),
        ],
      ],
    );
  }

  // ===============================
  // STEP 3: Photos & Description
  // ===============================
  Widget _buildStep3Photos() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _formSectionTitle('Vehicle Photos'),
        const SizedBox(height: 8),
        Text(
          'Add at least 3 photos (front, rear, interior). Clear photos increase interest by 70%.',
          style: GoogleFonts.inter(
            fontSize: 12,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 16),
        GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          children: [
            for (int i = 0; i < _photos.length; i++)
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.memory(_photos[i], fit: BoxFit.cover),
                    Positioned(
                      top: 4,
                      right: 4,
                      child: GestureDetector(
                        onTap: () => setState(() => _photos.removeAt(i)),
                        child: Container(
                          padding: const EdgeInsets.all(2),
                          decoration: const BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.close,
                            size: 14,
                            color: AppColors.error,
                          ),
                        ),
                      ),
                    ),
                    if (i == 0)
                      Positioned(
                        bottom: 4,
                        left: 4,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.85),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            'Cover',
                            style: GoogleFonts.inter(
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            // Add-photo tile (camera or gallery)
            GestureDetector(
              onTap: _showPhotoSourceSheet,
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.accent),
                ),
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.add_a_photo_outlined,
                        color: AppColors.accent,
                        size: 26,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Add Photo',
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppColors.accent,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),

        _formSectionTitle('Description & Highlights'),
        const SizedBox(height: 12),
        AutoCellTextField(
          hint:
              'Describe condition, service record, options, and why you are selling...',
          controller: _descController,
          maxLines: 4,
        ),
        const SizedBox(height: 16),

        _formSectionTitle('Location'),
        const SizedBox(height: 12),
        AutoCellTextField(
          label: 'City, Country',
          hint: 'e.g. Vilnius, Lithuania',
          controller: _locationController,
          prefixIcon: const Icon(
            Icons.location_on_outlined,
            color: AppColors.primary,
          ),
        ),
      ],
    );
  }

  // ===============================
  // STEP 4: Review
  // ===============================
  Widget _buildStep4Review() {
    final priceDisplay = _saleType == SaleType.fixedPrice
        ? '€${_priceController.text}'
        : 'Starting: €${_startingBidController.text} (Auction)';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _formSectionTitle('Summary Preview'),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_photos.isNotEmpty) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.memory(
                    _photos.first,
                    height: 160,
                    width: double.infinity,
                    fit: BoxFit.cover,
                  ),
                ),
                const SizedBox(height: 12),
              ],
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '$_selectedBrand ${_modelController.text}',
                    style: GoogleFonts.inter(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: _saleType == SaleType.auction
                          ? AppColors.auctionLight
                          : AppColors.successLight,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      _saleType == SaleType.auction ? 'Auction' : 'Fixed Price',
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: _saleType == SaleType.auction
                            ? AppColors.auction
                            : AppColors.success,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                priceDisplay,
                style: GoogleFonts.inter(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary,
                ),
              ),
              const Divider(height: 24, color: AppColors.border),
              _reviewRow('Year', '$_selectedYear'),
              _reviewRow('Mileage', '${_mileageController.text} km'),
              _reviewRow('Fuel Type', _selectedFuel),
              _reviewRow('Transmission', _selectedTransmission),
              _reviewRow('Body Type', _selectedBody),
              _reviewRow('Power', '${_powerController.text} kW'),
              _reviewRow('Condition', _condition),
              _reviewRow('Location', _locationController.text),
              _reviewRow(
                'Photos',
                _photos.isEmpty ? 'None added' : '${_photos.length} added',
              ),
              if (_saleType == SaleType.auction) ...[
                _reviewRow(
                  'Reserve Price',
                  _reservePriceController.text.isEmpty
                      ? 'None'
                      : '€${_reservePriceController.text}',
                ),
                _reviewRow('Duration', '$_auctionDurationDays days'),
                _reviewRow('Min. Bid Increment', '€${_minIncrement.toInt()}'),
              ],
            ],
          ),
        ),
        const SizedBox(height: 20),

        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.accent.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.accent.withValues(alpha: 0.3)),
          ),
          child: Row(
            children: [
              const Icon(Icons.verified_user_outlined, color: AppColors.accent),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Auto Cell guarantees safe transactions and verifies all buyers before bidding.',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    color: AppColors.primary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _reviewRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 13,
              color: AppColors.textSecondary,
            ),
          ),
          Text(
            value,
            style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }

  Widget _formSectionTitle(String title) {
    return Text(
      title,
      style: GoogleFonts.inter(
        fontSize: 15,
        fontWeight: FontWeight.w700,
        color: AppColors.primary,
      ),
    );
  }

  Widget _selectorDropdown({
    required String label,
    required String value,
    required List<String> items,
    required ValueChanged<String?> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 12,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.border),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: value,
              isExpanded: true,
              items: items
                  .map((i) => DropdownMenuItem(value: i, child: Text(i)))
                  .toList(),
              onChanged: onChanged,
            ),
          ),
        ),
      ],
    );
  }
}
