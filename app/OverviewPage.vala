/* -*- Mode: Vala; indent-tabs-mode: nil; tab-width: 2 -*-
 *
 * SPDX-License-Identifier: GPL-3.0-or-later
 * SPDX-FileCopyrightText: Michael Terry
 */

using GLib;

[GtkTemplate (ui = "/org/gnome/DejaDup/OverviewPage.ui")]
public class OverviewPage : Adw.Bin
{
  [GtkChild]
  unowned Adw.ActionRow storage_row;

  construct {
    var watcher = DejaDup.BackendWatcher.get_instance();
    watcher.changed.connect(update_storage_row);

    update_storage_row();
  }

  void update_storage_row()
  {
    var backend = DejaDup.Backend.get_default();
    storage_row.subtitle = backend.get_location_pretty();
  }
}
