/* -*- Mode: Vala; indent-tabs-mode: nil; tab-width: 2 -*- */
/*
    This file is part of Déjà Dup.
    For copyright information, see AUTHORS.

    Déjà Dup is free software: you can redistribute it and/or modify
    it under the terms of the GNU General Public License as published by
    the Free Software Foundation, either version 3 of the License, or
    (at your option) any later version.

    Déjà Dup is distributed in the hope that it will be useful,
    but WITHOUT ANY WARRANTY; without even the implied warranty of
    MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
    GNU General Public License for more details.

    You should have received a copy of the GNU General Public License
    along with Déjà Dup.  If not, see <http://www.gnu.org/licenses/>.
*/

using GLib;

public class BorgPlugin : DejaDup.ToolPlugin
{
  bool has_been_setup = false;

  construct
  {
    name = "Borg";
  }

  public override string[] get_dependencies()
  {
    return Config.BORG_PACKAGES.split(",");
  }

  const int REQUIRED_MAJOR = 1;
  const int REQUIRED_MINOR = 1;
  const int REQUIRED_MICRO = 5;
  void do_initial_setup () throws Error
  {
    string output, stderr;
    Process.spawn_command_line_sync("borg --version", out output, out stderr, null);

    var tokens = output.split(" ");
    if (tokens == null || tokens.length != 2)
      tokens = stderr.split(" "); // sometimes borg prints version on stderr...?
    if (tokens == null || tokens.length != 2)
      throw new SpawnError.FAILED(_("Could not understand borg version."));

    var version_string = tokens[1].strip();

    int major, minor, micro;
    if (!DejaDup.parse_version(version_string, out major, out minor, out micro))
      throw new SpawnError.FAILED(_("Could not understand borg version ‘%s’.").printf(version_string));

    if (!DejaDup.meets_version(major, minor, micro, REQUIRED_MAJOR, REQUIRED_MINOR, REQUIRED_MICRO)) {
      var msg = _("Déjà Dup Backup Tool requires at least version %d.%d.%.2d of borg, " +
                  "but only found version %d.%d.%.2d");
      throw new SpawnError.FAILED(msg.printf(REQUIRED_MAJOR, REQUIRED_MINOR, REQUIRED_MICRO, major, minor, micro));
    }
  }

  public override DejaDup.ToolJob create_job () throws Error
  {
    if (!has_been_setup) {
      do_initial_setup();
      has_been_setup = true;
    }
    return new BorgJob();
  }
}
