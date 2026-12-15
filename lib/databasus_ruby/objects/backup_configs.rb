# frozen_string_literal: true

module DatabasusRuby
  # How each database is backed up: schedule, retention, storage, encryption.
  #
  #   config = client.backup_configs.get(database.id)
  #   config.settings.schedule.time_of_day     # => "04:00"
  #   config.cleanup.pending_file_count        # read-only, computed by the server
  #
  #   client.backup_configs.update(database.id, config, isBackupsEnabled: false)
  #
  # A database has exactly one config and the config has no id of its own: it
  # is addressed by the database's id. A config that was never saved reads as
  # the default of the database's method.
  #
  # `settings` is discriminated by its `type`: LOGICAL (`schedule`, `retention`,
  # `isRetryIfFailed`, `maxFailedTriesCount`, `notificationTriggers`) or
  # PHYSICAL (`fullBackupSchedule`, `incrementalBackupSchedule`, `retention`,
  # `walLagThresholdBytes`, `notificationTriggers`).
  class BackupConfigs < Object
    include Endpoint

    ENCRYPTIONS = %w[NONE ENCRYPTED].freeze
    SETTINGS_TYPES = %w[LOGICAL PHYSICAL].freeze
    SCHEDULE_TYPES = %w[HOURLY DAILY WEEKLY MONTHLY CRON].freeze
    LOGICAL_RETENTION_POLICIES = %w[TIME_PERIOD COUNT GFS].freeze
    PHYSICAL_RETENTION_POLICIES = %w[CHAINS FULL_BACKUPS CHAINS_AND_FULL_BACKUPS].freeze
    RETENTION_PERIODS = %w[
      DAY WEEK MONTH THREE_MONTHS SIX_MONTHS YEAR TWO_YEARS THREE_YEARS FOUR_YEARS FIVE_YEARS FOREVER
    ].freeze
    NOTIFICATION_TRIGGERS = %w[BACKUP_FAILED BACKUP_SUCCESS CHAIN_BROKEN WAL_GAP].freeze

    # The fields the server computes; PUT takes everything else.
    READ_ONLY_KEYS = %w[databaseId cleanup].freeze

    # GET /backup-configs — the saved configs of a workspace or of a storage,
    # ordered by database id. Databases whose config was never saved are not
    # listed. Pass at most one of `workspace_id` and `storage_id`; with
    # neither, the client's default workspace is used.
    def list(workspace_id: nil, storage_id: nil, limit: nil, after: nil)
      raise ArgumentError, "pass either workspace_id or storage_id, not both" if workspace_id && storage_id

      scope = storage_id ? { storageId: storage_id } : { workspaceId: workspace_id || client.workspace_id! }
      collection(http_get("backup-configs", scope.merge(limit: limit, after: after)))
    end
    alias all list

    # GET /backup-configs/{databaseId}
    def get(database_id)
      object(http_get("backup-configs/#{escape(database_id)}"))
    end
    alias find get

    # PUT /backup-configs/{databaseId} — saves the whole config.
    #
    # The body needs `isBackupsEnabled`, `storageId` (null to name none),
    # `encryption` and `settings`. Pass a config read with #get as `config` to
    # change only some of them; `changes` are merged over it at the top level,
    # so a change to `settings` must carry the whole settings object.
    #
    #   config = client.backup_configs.get(id)
    #   client.backup_configs.update(id, config, storageId: other_storage.id)
    #
    # Saving a logical config with another storage deletes the database's
    # logical backups and raises ConflictError (`in_use`) while one is running.
    def update(database_id, config = nil, **changes)
      body = stringify_keys(config).merge(stringify_keys(changes)).except(*READ_ONLY_KEYS)
      # Sent as is: a null storageId is meaningful here and must not be dropped.
      object(http_put("backup-configs/#{escape(database_id)}", body, keep_nils: true))
    end
    alias save update

    private

    def stringify_keys(attributes)
      return {} if attributes.nil?

      attributes.to_h.transform_keys(&:to_s)
    end
  end
end
