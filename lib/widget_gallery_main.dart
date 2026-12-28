import 'package:flutter/widgets.dart';

import 'widget_gallery/widget_gallery_app.dart';

void main() => runApp(
  const WidgetGalleryApp(
    openForms: bool.fromEnvironment('BATERIKU_GALLERY_FORMS'),
    initialSection: bool.fromEnvironment('BATERIKU_GALLERY_NAVIGATION')
        ? GallerySection.navigation
        : bool.fromEnvironment('BATERIKU_GALLERY_SHEETS')
        ? GallerySection.sheets
        : bool.fromEnvironment('BATERIKU_GALLERY_BOOKING_CONTROLS')
        ? GallerySection.bookingControls
        : bool.fromEnvironment('BATERIKU_GALLERY_FEEDBACK_PROGRESS_CARDS')
        ? GallerySection.feedbackProgressCards
        : null,
  ),
);
