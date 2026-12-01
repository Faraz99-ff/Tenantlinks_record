import 'dart:io' show File;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../models/house_model.dart';
import '../theme/app_theme.dart';
import 'addtenants.dart';

class PropertyPickerSheet extends StatelessWidget {
  final List<HouseModel> houses;

  const PropertyPickerSheet({super.key, required this.houses});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          /// HANDLE BAR
          Container(
            width: 50,
            height: 5,
            decoration: BoxDecoration(
              color: Colors.grey.shade300,
              borderRadius: BorderRadius.circular(10),
            ),
          ),

          const SizedBox(height: 15),

          const Text(
            "Select Property",
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),

          const SizedBox(height: 10),

          /// LIST
          Flexible(
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: houses.length,
              itemBuilder: (context, index) {
                final house = houses[index];

                return Card(
                  elevation: 0,
                  margin: const EdgeInsets.symmetric(vertical: 6),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: const BorderSide(color: AppColors.border),
                  ),
                  child: ListTile(
                    contentPadding: const EdgeInsets.all(12),

                    /// IMAGE
                    leading: ClipRRect(
                      borderRadius: BorderRadius.circular(10),

                      child:
                          (!kIsWeb &&
                              house.localImage.isNotEmpty &&
                              File(house.localImage).existsSync())
                          ? Image.file(
                              File(house.localImage),
                              width: 56,
                              height: 56,
                              fit: BoxFit.cover,
                              errorBuilder: (context, error, stackTrace) {
                                return Container(
                                  width: 56,
                                  height: 56,
                                  color: AppColors.primaryLight,
                                  child: const Icon(
                                    Icons.home_work_rounded,
                                    color: AppColors.primary,
                                  ),
                                );
                              },
                            )
                          : (house.imageUrl.isNotEmpty)
                          ? Image.network(
                              house.imageUrl,
                              width: 56,
                              height: 56,
                              fit: BoxFit.cover,
                              errorBuilder: (context, error, stackTrace) {
                                return Container(
                                  width: 56,
                                  height: 56,
                                  color: AppColors.primaryLight,
                                  child: const Icon(
                                    Icons.home_work_rounded,
                                    color: AppColors.primary,
                                  ),
                                );
                              },
                            )
                          : Container(
                              width: 56,
                              height: 56,
                              color: AppColors.primaryLight,
                              child: const Icon(
                                Icons.home_work_rounded,
                                color: AppColors.primary,
                              ),
                            ),
                    ),

                    /// PROPERTY INFO
                    title: Text(
                      house.houseName,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),

                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          house.location,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(house.portionType),
                      ],
                    ),

                    /// ACTION
                    trailing: const Icon(Icons.arrow_forward_ios, size: 18),

                    onTap: () {
                      Navigator.pop(context);

                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => Addtenant(house: house),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
