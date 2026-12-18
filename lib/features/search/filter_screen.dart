import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_colors.dart';

class FilterScreen extends StatefulWidget {
  const FilterScreen({super.key});

  @override
  State<FilterScreen> createState() => _FilterScreenState();
}

class _FilterScreenState extends State<FilterScreen> {
  String? _selectedBrand;
  final _modelController = TextEditingController();
  final _minPriceController = TextEditingController();
  final _maxPriceController = TextEditingController();
  final _yearFromController = TextEditingController();
  final _yearToController = TextEditingController();
  final _maxMileageController = TextEditingController();
  String? _selectedFuel;
  String? _selectedTransmission;
  String? _selectedBodyType;
  String? _selectedLocation;
  String? _selectedSaleType;

  final _brands = [
    'BMW',
    'Audi',
    'Mercedes-Benz',
    'Volkswagen',
    'Toyota',
    'Volvo',
    'Škoda',
    'Ford',
    'Honda',
    'Tesla',
  ];
  final _fuels = ['Petrol', 'Diesel', 'Hybrid', 'Electric'];
  final _transmissions = ['Automatic', 'Manual'];
  final _bodyTypes = [
    'Sedan',
    'Hatchback',
    'Wagon',
    'SUV',
    'Sportback',
    'Coupe',
    'Convertible',
  ];
  final _locations = ['Vilnius', 'Kaunas', 'Klaipėda'];
  final _saleTypes = ['Fixed Price', 'Auction'];

  void _reset() {
    setState(() {
      _selectedBrand = null;
      _modelController.clear();
      _minPriceController.clear();
      _maxPriceController.clear();
      _yearFromController.clear();
      _yearToController.clear();
      _maxMileageController.clear();
      _selectedFuel = null;
      _selectedTransmission = null;
      _selectedBodyType = null;
      _selectedLocation = null;
      _selectedSaleType = null;
    });
  }

  @override
  void dispose() {
    _modelController.dispose();
    _minPriceController.dispose();
    _maxPriceController.dispose();
    _yearFromController.dispose();
    _yearToController.dispose();
    _maxMileageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text('Filters'),
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => context.pop(),
        ),
        actions: [TextButton(onPressed: _reset, child: const Text('Reset'))],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildDropdown('Brand', _selectedBrand, _brands, (val) {
              setState(() => _selectedBrand = val);
            }),
            const SizedBox(height: 16),
            _buildTextField(
              'Model',
              'e.g. 320d, A4, Golf',
              controller: _modelController,
            ),
            const SizedBox(height: 16),
            // Price range
            Text('Price Range', style: _labelStyle()),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _minPriceController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      hintText: 'Min €',
                      prefixText: '€ ',
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _maxPriceController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      hintText: 'Max €',
                      prefixText: '€ ',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            // Year range
            Text('Year Range', style: _labelStyle()),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _yearFromController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(hintText: 'From'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _yearToController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(hintText: 'To'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _buildTextField(
              'Maximum Mileage',
              'e.g. 100000',
              controller: _maxMileageController,
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 16),
            _buildDropdown('Fuel Type', _selectedFuel, _fuels, (val) {
              setState(() => _selectedFuel = val);
            }),
            const SizedBox(height: 16),
            _buildDropdown(
              'Transmission',
              _selectedTransmission,
              _transmissions,
              (val) {
                setState(() => _selectedTransmission = val);
              },
            ),
            const SizedBox(height: 16),
            _buildDropdown('Body Type', _selectedBodyType, _bodyTypes, (val) {
              setState(() => _selectedBodyType = val);
            }),
            const SizedBox(height: 16),
            _buildDropdown('Location', _selectedLocation, _locations, (val) {
              setState(() => _selectedLocation = val);
            }),
            const SizedBox(height: 16),
            // Sale Type
            Text('Sale Type', style: _labelStyle()),
            const SizedBox(height: 8),
            Row(
              children: _saleTypes.map((type) {
                final isSelected = _selectedSaleType == type;
                return Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(
                      right: type != _saleTypes.last ? 8 : 0,
                    ),
                    child: GestureDetector(
                      onTap: () {
                        setState(() {
                          _selectedSaleType = isSelected ? null : type;
                        });
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? AppColors.accent.withValues(alpha: 0.1)
                              : AppColors.backgroundLight,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isSelected
                                ? AppColors.accent
                                : AppColors.border,
                          ),
                        ),
                        child: Center(
                          child: Text(
                            type,
                            style: GoogleFonts.inter(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: isSelected
                                  ? AppColors.accent
                                  : AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 32),
            // Show results button
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => context.pop(
                  <String, dynamic>{
                    'brand': _selectedBrand,
                    'model': _modelController.text.trim(),
                    'minPrice': double.tryParse(_minPriceController.text),
                    'maxPrice': double.tryParse(_maxPriceController.text),
                    'yearFrom': int.tryParse(_yearFromController.text),
                    'yearTo': int.tryParse(_yearToController.text),
                    'maxMileage': int.tryParse(_maxMileageController.text),
                    'fuelType': _selectedFuel,
                    'transmission': _selectedTransmission,
                    'bodyType': _selectedBodyType,
                    'location': _selectedLocation,
                    'saleType': _selectedSaleType,
                  }..removeWhere((k, v) => v == null || v == ''),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Text(
                  'Show Results',
                  style: GoogleFonts.inter(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  TextStyle _labelStyle() => GoogleFonts.inter(
    fontSize: 13,
    fontWeight: FontWeight.w600,
    color: AppColors.textSecondary,
  );

  Widget _buildDropdown(
    String label,
    String? value,
    List<String> items,
    ValueChanged<String?> onChanged,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: _labelStyle()),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          value: value,
          decoration: InputDecoration(
            hintText: 'Select $label',
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: AppColors.border),
            ),
          ),
          items: items
              .map((item) => DropdownMenuItem(value: item, child: Text(item)))
              .toList(),
          onChanged: onChanged,
        ),
      ],
    );
  }

  Widget _buildTextField(
    String label,
    String hint, {
    TextEditingController? controller,
    TextInputType? keyboardType,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: _labelStyle()),
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          keyboardType: keyboardType,
          decoration: InputDecoration(hintText: hint),
        ),
      ],
    );
  }
}
