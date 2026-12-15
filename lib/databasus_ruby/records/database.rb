# frozen_string_literal: true

module DatabasusRuby
  # One database, as returned by the Databases endpoint.
  #
  #   database = client.databases.get(id)
  #   database.backups(status: "COMPLETED")
  #   database.backup                       # queue a run
  #   database.backup_config.settings.schedule
  #   database.settings.database            # name of the database on its server (PostgreSQL)
  #
  # They delegate to the Backups and BackupConfigs endpoints, which own the
  # requests.
  class Database < Record
    # Takes the same filters as Backups#list.
    def backups(**filters)
      client.backups.list(database_id: id!, **filters)
    end

    def backup
      client.backups.create(database_id: id!)
    end

    def backup_config
      client.backup_configs.get(id!)
    end
  end
end
