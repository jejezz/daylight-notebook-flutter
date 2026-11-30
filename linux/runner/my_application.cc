#include "my_application.h"

#include <flutter_linux/flutter_linux.h>
#ifdef GDK_WINDOWING_X11
#include <gdk/gdkx.h>
#endif

#include "flutter/generated_plugin_registrant.h"
#include "system_fonts.h"

// Single instance and "open this file" requests (FEATURES.md O-02, O-03).
// Changed from the Flutter template: the application is unique (no
// G_APPLICATION_NON_UNIQUE) and handles its command line. The first launch
// passes its arguments to Dart as entrypoint arguments; a later launch is
// forwarded by GApplication over D-Bus to this process, which turns its file
// arguments into absolute paths and sends them on the same channel as macOS
// (AppDelegate.swift) and Windows (single_instance.h):
// art.zoomon.daylightnotebook/open, method "open", queued until Dart calls
// "ready" (lib/core/platform/open_requests.dart). Without a D-Bus session the
// app simply runs as its own primary instance.

static constexpr char kOpenChannel[] = "art.zoomon.daylightnotebook/open";

struct _MyApplication {
  GtkApplication parent_instance;
  char** dart_entrypoint_arguments;
  GtkWindow* window;
  FlMethodChannel* open_channel;
  FlMethodChannel* fonts_channel;  // installed fonts (system_fonts.h)
  gboolean dart_ready;
  GPtrArray* pending_paths;  // gchar*, owned
};

G_DEFINE_TYPE(MyApplication, my_application, GTK_TYPE_APPLICATION)

// Called when first Flutter frame received.
static void first_frame_cb(MyApplication* self, FlView* view) {
  gtk_widget_show(gtk_widget_get_toplevel(GTK_WIDGET(view)));
}

// Sends the queued paths to Dart once it is ready.
static void flush_open_requests(MyApplication* self) {
  if (!self->dart_ready || self->open_channel == nullptr ||
      self->pending_paths->len == 0) {
    return;
  }
  g_autoptr(FlValue) paths = fl_value_new_list();
  for (guint i = 0; i < self->pending_paths->len; i++) {
    fl_value_append_take(
        paths, fl_value_new_string(static_cast<const gchar*>(
                   g_ptr_array_index(self->pending_paths, i))));
  }
  g_ptr_array_set_size(self->pending_paths, 0);
  fl_method_channel_invoke_method(self->open_channel, "open", paths, nullptr,
                                  nullptr, nullptr);
}

static void open_method_call_cb(FlMethodChannel* channel,
                                FlMethodCall* method_call,
                                gpointer user_data) {
  MyApplication* self = MY_APPLICATION(user_data);
  if (g_strcmp0(fl_method_call_get_name(method_call), "ready") == 0) {
    self->dart_ready = TRUE;
    fl_method_call_respond_success(method_call, nullptr, nullptr);
    flush_open_requests(self);
  } else {
    fl_method_call_respond_not_implemented(method_call, nullptr);
  }
}

// Implements GApplication::activate.
static void my_application_activate(GApplication* application) {
  MyApplication* self = MY_APPLICATION(application);
  if (self->window != nullptr) {
    // Launched again (from the desktop, or a second launch without files).
    gtk_window_present(self->window);
    return;
  }
  GtkWindow* window =
      GTK_WINDOW(gtk_application_window_new(GTK_APPLICATION(application)));
  self->window = window;
  // Cleared when the window goes away, so a late forwarded launch ignores it.
  g_signal_connect(window, "destroy", G_CALLBACK(gtk_widget_destroyed),
                   &self->window);

  // Use a header bar when running in GNOME as this is the common style used
  // by applications and is the setup most users will be using (e.g. Ubuntu
  // desktop).
  // If running on X and not using GNOME then just use a traditional title bar
  // in case the window manager does more exotic layout, e.g. tiling.
  // If running on Wayland assume the header bar will work (may need changing
  // if future cases occur).
  gboolean use_header_bar = TRUE;
#ifdef GDK_WINDOWING_X11
  GdkScreen* screen = gtk_window_get_screen(window);
  if (GDK_IS_X11_SCREEN(screen)) {
    const gchar* wm_name = gdk_x11_screen_get_window_manager_name(screen);
    if (g_strcmp0(wm_name, "GNOME Shell") != 0) {
      use_header_bar = FALSE;
    }
  }
#endif
  if (use_header_bar) {
    GtkHeaderBar* header_bar = GTK_HEADER_BAR(gtk_header_bar_new());
    gtk_widget_show(GTK_WIDGET(header_bar));
    gtk_header_bar_set_title(header_bar, "Daylight Notebook");
    gtk_header_bar_set_show_close_button(header_bar, TRUE);
    gtk_window_set_titlebar(window, GTK_WIDGET(header_bar));
  } else {
    gtk_window_set_title(window, "Daylight Notebook");
  }

  gtk_window_set_default_size(window, 1280, 720);

  g_autoptr(FlDartProject) project = fl_dart_project_new();
  fl_dart_project_set_dart_entrypoint_arguments(
      project, self->dart_entrypoint_arguments);

  FlView* view = fl_view_new(project);
  GdkRGBA background_color;
  // Background defaults to black, override it here if necessary, e.g. #00000000
  // for transparent.
  gdk_rgba_parse(&background_color, "#000000");
  fl_view_set_background_color(view, &background_color);
  gtk_widget_show(GTK_WIDGET(view));
  gtk_container_add(GTK_CONTAINER(window), GTK_WIDGET(view));

  // Show the window when Flutter renders.
  // Requires the view to be realized so we can start rendering.
  g_signal_connect_swapped(view, "first-frame", G_CALLBACK(first_frame_cb),
                           self);
  gtk_widget_realize(GTK_WIDGET(view));

  fl_register_plugins(FL_PLUGIN_REGISTRY(view));

  g_autoptr(FlStandardMethodCodec) codec = fl_standard_method_codec_new();
  self->open_channel = fl_method_channel_new(
      fl_engine_get_binary_messenger(fl_view_get_engine(view)), kOpenChannel,
      FL_METHOD_CODEC(codec));
  fl_method_channel_set_method_call_handler(self->open_channel,
                                            open_method_call_cb, self, nullptr);

  self->fonts_channel = system_fonts_channel_new(
      fl_engine_get_binary_messenger(fl_view_get_engine(view)));

  gtk_widget_grab_focus(GTK_WIDGET(view));
}

// Implements GApplication::command_line. Runs in the primary instance, for its
// own launch and for every later launch forwarded to it.
static gint my_application_command_line(GApplication* application,
                                        GApplicationCommandLine* command_line) {
  MyApplication* self = MY_APPLICATION(application);
  gint argc = 0;
  gchar** argv = g_application_command_line_get_arguments(command_line, &argc);
  if (self->window == nullptr) {
    // First launch: Dart reads the files from its entrypoint arguments.
    // Strip out the first argument as it is the binary name.
    g_clear_pointer(&self->dart_entrypoint_arguments, g_strfreev);
    self->dart_entrypoint_arguments = g_strdupv(argc > 0 ? argv + 1 : argv);
    g_application_activate(application);
  } else {
    for (gint i = 1; i < argc; i++) {
      // Options (flutter run adds some) are not files, as in pathsFromArgs.
      if (argv[i][0] == '\0' || argv[i][0] == '-') continue;
      // Relative to the directory of the launch that sent them. Joined by hand,
      // not with g_application_command_line_create_file_for_arg: that reads
      // "notes.txt:12" (FEATURES.md O-04) as a URI with the scheme "notes.txt".
      const gchar* cwd = g_application_command_line_get_cwd(command_line);
      gchar* path = g_path_is_absolute(argv[i]) || cwd == nullptr
                        ? g_strdup(argv[i])
                        : g_build_filename(cwd, argv[i], nullptr);
      g_ptr_array_add(self->pending_paths, path);
    }
    flush_open_requests(self);
    gtk_window_present(self->window);
  }
  g_strfreev(argv);
  return 0;
}

// Implements GApplication::startup.
static void my_application_startup(GApplication* application) {
  // MyApplication* self = MY_APPLICATION(object);

  // Perform any actions required at application startup.

  G_APPLICATION_CLASS(my_application_parent_class)->startup(application);
}

// Implements GApplication::shutdown.
static void my_application_shutdown(GApplication* application) {
  // MyApplication* self = MY_APPLICATION(object);

  // Perform any actions required at application shutdown.

  G_APPLICATION_CLASS(my_application_parent_class)->shutdown(application);
}

// Implements GObject::dispose.
static void my_application_dispose(GObject* object) {
  MyApplication* self = MY_APPLICATION(object);
  g_clear_pointer(&self->dart_entrypoint_arguments, g_strfreev);
  g_clear_object(&self->open_channel);
  g_clear_object(&self->fonts_channel);
  g_clear_pointer(&self->pending_paths, g_ptr_array_unref);
  G_OBJECT_CLASS(my_application_parent_class)->dispose(object);
}

static void my_application_class_init(MyApplicationClass* klass) {
  G_APPLICATION_CLASS(klass)->activate = my_application_activate;
  G_APPLICATION_CLASS(klass)->command_line = my_application_command_line;
  G_APPLICATION_CLASS(klass)->startup = my_application_startup;
  G_APPLICATION_CLASS(klass)->shutdown = my_application_shutdown;
  G_OBJECT_CLASS(klass)->dispose = my_application_dispose;
}

static void my_application_init(MyApplication* self) {
  self->pending_paths = g_ptr_array_new_with_free_func(g_free);
}

MyApplication* my_application_new() {
  // Set the program name to the application ID, which helps various systems
  // like GTK and desktop environments map this running application to its
  // corresponding .desktop file. This ensures better integration by allowing
  // the application to be recognized beyond its binary name.
  g_set_prgname(APPLICATION_ID);

  return MY_APPLICATION(g_object_new(my_application_get_type(),
                                     "application-id", APPLICATION_ID, "flags",
                                     G_APPLICATION_HANDLES_COMMAND_LINE,
                                     nullptr));
}
