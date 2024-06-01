/* -*- Mode: Vala; indent-tabs-mode: nil; tab-width: 2 -*-
 *
 * SPDX-License-Identifier: GPL-3.0-or-later
 * SPDX-FileCopyrightText: Michael Terry
 */

using GLib;

[GtkTemplate (ui = "/org/gnome/DejaDup/ConfigFolderRow.ui")]
public class ConfigFolderRow : Adw.ActionRow
{
  public File file {get; set;}
  public bool check_access {get; set;}

  public signal void remove_clicked();

  [GtkChild]
  unowned Gtk.Image warning_icon;

  construct {
    notify["file"].connect(() => {update_row.begin();});
    notify["check-access"].connect(() => {update_row.begin();});
    update_row.begin();
  }

  async void update_row()
  {
    title = file == null ? "" : yield DejaDup.get_nickname(file);
    warning_icon.visible = false;

    if (check_access && file != null) {
      var install_env = DejaDup.InstallEnv.instance();

      if (!file.is_native()) {
        warning_icon.visible = true;
        warning_icon.tooltip_text = _("This folder cannot be backed up because it is a network folder.");
      } else if (!install_env.is_file_available(file)) {
        warning_icon.visible = true;
        warning_icon.tooltip_text = _("This folder cannot be backed up because Backups does not have access to it.");
      }
    }
  }

  [GtkCallback]
  void on_remove_clicked()
  {
    remove_clicked();
  }
}
