/* -*- Mode: Vala; indent-tabs-mode: nil; tab-width: 2 -*-
 *
 * SPDX-License-Identifier: GPL-3.0-or-later
 * SPDX-FileCopyrightText: Michael Terry
 */

using GLib;

[GtkTemplate (ui = "/org/gnome/DejaDup/OverviewPage.ui")]
public class OverviewPage : Adw.NavigationPage
{
  public signal void browse(bool all);

  [GtkChild]
  unowned Adw.ActionRow storage_row;
  [GtkChild]
  unowned HelpButton storage_warning_button;
  [GtkChild]
  unowned Gtk.Label storage_warning_label;
  [GtkChild]
  unowned Adw.ButtonRow browse_latest_row;
  [GtkChild]
  unowned Adw.ButtonRow browse_all_row;
  [GtkChild]
  unowned Gtk.Button backup_button;

  construct {
    var backend_watcher = DejaDup.BackendWatcher.get_instance();
    backend_watcher.changed.connect(() => {update_storage_row.begin();});
    update_storage_row.begin();

    var op_watcher = DejaDup.OperationWatcher.get_instance();
    op_watcher.bind_property(
      "active", backup_button, "sensitive",
      BindingFlags.SYNC_CREATE | BindingFlags.INVERT_BOOLEAN
    );
    op_watcher.bind_property(
      "active", browse_latest_row, "sensitive",
      BindingFlags.SYNC_CREATE | BindingFlags.INVERT_BOOLEAN
    );
    op_watcher.bind_property(
      "active", browse_all_row, "sensitive",
      BindingFlags.SYNC_CREATE | BindingFlags.INVERT_BOOLEAN
    );
  }

  async void update_storage_row()
  {
    var backend = DejaDup.Backend.get_default();
    storage_row.subtitle = yield backend.get_location_pretty();

    string reason;
    if (backend.is_acceptable(out reason)) {
      storage_warning_button.visible = false;
      storage_row.remove_css_class("error");
    }
    else {
      storage_warning_button.visible = true;
      storage_warning_label.label = reason;
      storage_row.add_css_class("error");
    }
  }

  [GtkCallback]
  void on_browse_latest_activated()
  {
    browse(false);
  }

  [GtkCallback]
  void on_browse_all_activated()
  {
    browse(true);
  }
}
