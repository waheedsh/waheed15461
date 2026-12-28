import 'package:flutter/material.dart';
import '../config/app_colors.dart';
import '../models/hall_model.dart';
import 'hall_image.dart';

class HallCard extends StatelessWidget {
  final HallModel hall;
  final VoidCallback? onTap;
  const HallCard({super.key, required this.hall, this.onTap});
  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      color: AppColors.paper,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: 130,
                width: double.infinity,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: HallImage(imageUrl: hall.imageUrl),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                hall.name,
                style: Theme.of(context)
                    .textTheme
                    .titleLarge
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              Text(hall.location,
                  style: const TextStyle(color: AppColors.muted)),
              const SizedBox(height: 10),
              Row(
                children: [
                  const Icon(Icons.star, size: 18, color: AppColors.gold),
                  Text(' ${hall.rating}'),
                  const Spacer(),
                  Text('From PKR ${hall.price.toInt()}'),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
