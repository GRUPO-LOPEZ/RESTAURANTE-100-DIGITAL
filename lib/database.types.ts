export type Json = string | number | boolean | null | { [key: string]: Json | undefined } | Json[];

export type Database = {
  audit: {
    Tables: {
      audit_events: {
        Row: {
          action: Database["audit"]["Enums"]["action"];
          actor_role_code: string | null;
          actor_roles: Json | null;
          actor_service_account_id: string | null;
          actor_subject: string | null;
          actor_type: Database["core"]["Enums"]["actor_type"] | null;
          actor_user_id: string | null;
          changed_fields: string[] | null;
          db_user: string;
          id: string;
          jwt_role: string | null;
          module: string | null;
          new_values: Json | null;
          occurred_at: string;
          old_values: Json | null;
          operation_id: string | null;
          reason: string | null;
          record_id: string;
          scope_brand_id: string | null;
          scope_group_id: string | null;
          scope_restaurant_id: string | null;
          sequence_number: number;
          source: Database["audit"]["Enums"]["change_origin"] | null;
          status: string | null;
          table_name: string;
          table_schema: string;
          transaction_id: number;
          event_digest: string | null;
        };
        ComputedFields: "event_digest";
        Insert: {
          action: Database["audit"]["Enums"]["action"];
          actor_role_code?: string | null;
          actor_roles?: Json | null;
          actor_service_account_id?: string | null;
          actor_subject?: string | null;
          actor_type?: Database["core"]["Enums"]["actor_type"] | null;
          actor_user_id?: string | null;
          changed_fields?: string[] | null;
          db_user?: string;
          id?: string;
          jwt_role?: string | null;
          module?: string | null;
          new_values?: Json | null;
          occurred_at?: string;
          old_values?: Json | null;
          operation_id?: string | null;
          reason?: string | null;
          record_id: string;
          scope_brand_id?: string | null;
          scope_group_id?: string | null;
          scope_restaurant_id?: string | null;
          sequence_number?: never;
          source?: Database["audit"]["Enums"]["change_origin"] | null;
          status?: string | null;
          table_name: string;
          table_schema: string;
          transaction_id?: number;
        };
        Update: {
          action?: Database["audit"]["Enums"]["action"];
          actor_role_code?: string | null;
          actor_roles?: Json | null;
          actor_service_account_id?: string | null;
          actor_subject?: string | null;
          actor_type?: Database["core"]["Enums"]["actor_type"] | null;
          actor_user_id?: string | null;
          changed_fields?: string[] | null;
          db_user?: string;
          id?: string;
          jwt_role?: string | null;
          module?: string | null;
          new_values?: Json | null;
          occurred_at?: string;
          old_values?: Json | null;
          operation_id?: string | null;
          reason?: string | null;
          record_id?: string;
          scope_brand_id?: string | null;
          scope_group_id?: string | null;
          scope_restaurant_id?: string | null;
          sequence_number?: never;
          source?: Database["audit"]["Enums"]["change_origin"] | null;
          status?: string | null;
          table_name?: string;
          table_schema?: string;
          transaction_id?: number;
        };
        Relationships: [];
      };
      audit_seals: {
        Row: {
          chain_hash: string;
          event_count: number;
          first_sequence: number;
          id: number;
          last_sequence: number;
          previous_hash: string;
          sealed_at: string;
        };
        ComputedFields: never;
        Insert: {
          chain_hash: string;
          event_count: number;
          first_sequence: number;
          id?: never;
          last_sequence: number;
          previous_hash: string;
          sealed_at?: string;
        };
        Update: {
          chain_hash?: string;
          event_count?: number;
          first_sequence?: number;
          id?: never;
          last_sequence?: number;
          previous_hash?: string;
          sealed_at?: string;
        };
        Relationships: [];
      };
      authentication_security_event_seals: {
        Row: {
          chain_hash: string;
          event_count: number;
          first_sequence: number;
          id: number;
          last_sequence: number;
          previous_hash: string;
          sealed_at: string;
        };
        ComputedFields: never;
        Insert: {
          chain_hash: string;
          event_count: number;
          first_sequence: number;
          id?: never;
          last_sequence: number;
          previous_hash: string;
          sealed_at?: string;
        };
        Update: {
          chain_hash?: string;
          event_count?: number;
          first_sequence?: number;
          id?: never;
          last_sequence?: number;
          previous_hash?: string;
          sealed_at?: string;
        };
        Relationships: [];
      };
      authentication_security_events: {
        Row: {
          actor_id: string | null;
          actor_subject: string | null;
          db_user: string;
          detail: Json | null;
          email: string | null;
          event_type: Database["audit"]["Enums"]["security_event_type"];
          id: string;
          ip_address: string | null;
          jwt_role: string | null;
          occurred_at: string;
          operation: string | null;
          reason: string | null;
          scope_brand_id: string | null;
          scope_group_id: string | null;
          scope_restaurant_id: string | null;
          sequence_number: number;
          user_agent: string | null;
          user_id: string | null;
          security_event_digest: string | null;
        };
        ComputedFields: "security_event_digest";
        Insert: {
          actor_id?: string | null;
          actor_subject?: string | null;
          db_user?: string;
          detail?: Json | null;
          email?: string | null;
          event_type: Database["audit"]["Enums"]["security_event_type"];
          id?: string;
          ip_address?: string | null;
          jwt_role?: string | null;
          occurred_at?: string;
          operation?: string | null;
          reason?: string | null;
          scope_brand_id?: string | null;
          scope_group_id?: string | null;
          scope_restaurant_id?: string | null;
          sequence_number?: never;
          user_agent?: string | null;
          user_id?: string | null;
        };
        Update: {
          actor_id?: string | null;
          actor_subject?: string | null;
          db_user?: string;
          detail?: Json | null;
          email?: string | null;
          event_type?: Database["audit"]["Enums"]["security_event_type"];
          id?: string;
          ip_address?: string | null;
          jwt_role?: string | null;
          occurred_at?: string;
          operation?: string | null;
          reason?: string | null;
          scope_brand_id?: string | null;
          scope_group_id?: string | null;
          scope_restaurant_id?: string | null;
          sequence_number?: never;
          user_agent?: string | null;
          user_id?: string | null;
        };
        Relationships: [];
      };
    };
    Views: {
      v_field_changes: {
        Row: {
          action: Database["audit"]["Enums"]["action"] | null;
          actor_role_code: string | null;
          actor_service_account_id: string | null;
          actor_user_id: string | null;
          event_id: string | null;
          field: string | null;
          module: string | null;
          new_value: Json | null;
          occurred_at: string | null;
          old_value: Json | null;
          operation_id: string | null;
          reason: string | null;
          record_id: string | null;
          scope_brand_id: string | null;
          scope_group_id: string | null;
          scope_restaurant_id: string | null;
          sequence_number: number | null;
          source: Database["audit"]["Enums"]["change_origin"] | null;
          table_name: string | null;
          table_schema: string | null;
        };
        ComputedFields: never;
        Relationships: [];
      };
    };
    Functions: {
      event_digest: {
        Args: {
          p_event: Omit<
            Database["audit"]["Tables"]["audit_events"]["Row"],
            Database["audit"]["Tables"]["audit_events"]["ComputedFields"]
          >;
        };
        Returns: string;
      };
      genesis_hash: { Args: Record<PropertyKey, never>; Returns: string };
      is_sensitive_key: { Args: { p_key: string }; Returns: boolean };
      log_security_event: {
        Args: {
          p_brand_id?: string;
          p_details?: Json;
          p_email?: string;
          p_event_type: Database["audit"]["Enums"]["security_event_type"];
          p_group_id?: string;
          p_ip?: string;
          p_operation: string;
          p_reason: string;
          p_restaurant_id?: string;
          p_target_user_id?: string;
          p_user_agent?: string;
        };
        Returns: string;
      };
      module_for: { Args: { p_schema: string; p_table: string }; Returns: string };
      redact: { Args: { p_excluded?: string[]; p_value: Json }; Returns: Json };
      row_digest: { Args: { p_row: Json }; Returns: string };
      seal_all: { Args: Record<PropertyKey, never>; Returns: Json };
      seal_events: {
        Args: { p_min_age?: string };
        Returns: {
          chain_hash: string;
          event_count: number;
          first_sequence: number;
          id: number;
          last_sequence: number;
          previous_hash: string;
          sealed_at: string;
        };
        SetofOptions: {
          from: "*";
          to: "audit_seals";
          isOneToOne: true;
          isSetofReturn: false;
        };
      };
      seal_security_events: {
        Args: { p_min_age?: string };
        Returns: {
          chain_hash: string;
          event_count: number;
          first_sequence: number;
          id: number;
          last_sequence: number;
          previous_hash: string;
          sealed_at: string;
        };
        SetofOptions: {
          from: "*";
          to: "authentication_security_event_seals";
          isOneToOne: true;
          isSetofReturn: false;
        };
      };
      security_event_digest: {
        Args: {
          p_event: Omit<
            Database["audit"]["Tables"]["authentication_security_events"]["Row"],
            Database["audit"]["Tables"]["authentication_security_events"]["ComputedFields"]
          >;
        };
        Returns: string;
      };
      security_genesis_hash: { Args: Record<PropertyKey, never>; Returns: string };
      try_uuid: { Args: { p_value: string }; Returns: string };
      untracked_columns: { Args: { p_schema: string; p_table: string }; Returns: string[] };
      verify_seals: {
        Args: Record<PropertyKey, never>;
        Returns: {
          expected_events: number;
          found_events: number;
          is_valid: boolean;
          seal_id: number;
        }[];
      };
      verify_security_seals: {
        Args: Record<PropertyKey, never>;
        Returns: {
          expected_events: number;
          found_events: number;
          is_valid: boolean;
          seal_id: number;
        }[];
      };
    };
    Enums: {
      action:
        | "insert"
        | "update"
        | "soft_delete"
        | "restore"
        | "delete"
        | "approve"
        | "reject"
        | "publish";
      change_origin:
        | "manual"
        | "edge_function"
        | "agent"
        | "import"
        | "integration"
        | "seed"
        | "maintenance"
        | "auth";
      security_event_type:
        | "login_succeeded"
        | "login_failed"
        | "account_locked"
        | "account_unlocked"
        | "operation_denied"
        | "account_disabled"
        | "account_reactivated"
        | "account_suspended"
        | "account_unsuspended"
        | "password_changed"
        | "mfa_enrolled"
        | "audit_exported"
        | "report_exported"
        | "sessions_closed"
        | "kitchen_pin_set"
        | "kitchen_pin_cleared"
        | "kitchen_pin_failed"
        | "kitchen_pin_locked"
        | "kitchen_session_opened"
        | "kitchen_device_registered"
        | "kitchen_device_revoked"
        | "kitchen_device_locked";
    };
    CompositeTypes: {
      [_ in never]: never;
    };
  };
  catalog: {
    Tables: {
      allergens: {
        Row: {
          code: string;
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          group_id: string;
          id: string;
          is_gluten: boolean;
          legal_reference: string | null;
          name: string;
          updated_at: string;
          updated_by: string | null;
          validated_at: string | null;
          validated_by: string | null;
        };
        ComputedFields: never;
        Insert: {
          code: string;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id: string;
          id?: string;
          is_gluten?: boolean;
          legal_reference?: string | null;
          name: string;
          updated_at?: string;
          updated_by?: string | null;
          validated_at?: string | null;
          validated_by?: string | null;
        };
        Update: {
          code?: string;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id?: string;
          id?: string;
          is_gluten?: boolean;
          legal_reference?: string | null;
          name?: string;
          updated_at?: string;
          updated_by?: string | null;
          validated_at?: string | null;
          validated_by?: string | null;
        };
        Relationships: [];
      };
      code_series: {
        Row: {
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          group_id: string;
          id: string;
          last_number: number;
          prefix: string;
          updated_at: string;
          updated_by: string | null;
        };
        ComputedFields: never;
        Insert: {
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id: string;
          id?: string;
          last_number?: number;
          prefix: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Update: {
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id?: string;
          id?: string;
          last_number?: number;
          prefix?: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Relationships: [];
      };
      ingredient_aliases: {
        Row: {
          alias: string;
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          group_id: string;
          id: string;
          ingredient_id: string;
          updated_at: string;
          updated_by: string | null;
        };
        ComputedFields: never;
        Insert: {
          alias: string;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id: string;
          id?: string;
          ingredient_id: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Update: {
          alias?: string;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id?: string;
          id?: string;
          ingredient_id?: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Relationships: [
          {
            foreignKeyName: "ingredient_aliases_ingredient_fkey";
            columns: ["ingredient_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "ingredients";
            referencedColumns: ["id", "group_id"];
          },
        ];
      };
      ingredient_allergens: {
        Row: {
          allergen_id: string;
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          group_id: string;
          id: string;
          ingredient_id: string;
          notes: string | null;
          source: Database["catalog"]["Enums"]["data_source"];
          status: Database["catalog"]["Enums"]["allergen_status"];
          updated_at: string;
          updated_by: string | null;
        };
        ComputedFields: never;
        Insert: {
          allergen_id: string;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id: string;
          id?: string;
          ingredient_id: string;
          notes?: string | null;
          source: Database["catalog"]["Enums"]["data_source"];
          status: Database["catalog"]["Enums"]["allergen_status"];
          updated_at?: string;
          updated_by?: string | null;
        };
        Update: {
          allergen_id?: string;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id?: string;
          id?: string;
          ingredient_id?: string;
          notes?: string | null;
          source?: Database["catalog"]["Enums"]["data_source"];
          status?: Database["catalog"]["Enums"]["allergen_status"];
          updated_at?: string;
          updated_by?: string | null;
        };
        Relationships: [
          {
            foreignKeyName: "ingredient_allergens_allergen_fkey";
            columns: ["allergen_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "allergens";
            referencedColumns: ["id", "group_id"];
          },
          {
            foreignKeyName: "ingredient_allergens_ingredient_fkey";
            columns: ["ingredient_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "ingredients";
            referencedColumns: ["id", "group_id"];
          },
        ];
      };
      ingredient_categories: {
        Row: {
          code: string | null;
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          description: string | null;
          group_id: string;
          icon: Database["catalog"]["Enums"]["category_icon"] | null;
          id: string;
          is_active: boolean;
          name: string;
          parent_id: string | null;
          stale_price_days: number | null;
          updated_at: string;
          updated_by: string | null;
          used_in_recipes: boolean;
          vat_confirmed_at: string | null;
          vat_rate: number;
        };
        ComputedFields: never;
        Insert: {
          code?: string | null;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          description?: string | null;
          group_id: string;
          icon?: Database["catalog"]["Enums"]["category_icon"] | null;
          id?: string;
          is_active?: boolean;
          name: string;
          parent_id?: string | null;
          stale_price_days?: number | null;
          updated_at?: string;
          updated_by?: string | null;
          used_in_recipes?: boolean;
          vat_confirmed_at?: string | null;
          vat_rate?: number;
        };
        Update: {
          code?: string | null;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          description?: string | null;
          group_id?: string;
          icon?: Database["catalog"]["Enums"]["category_icon"] | null;
          id?: string;
          is_active?: boolean;
          name?: string;
          parent_id?: string | null;
          stale_price_days?: number | null;
          updated_at?: string;
          updated_by?: string | null;
          used_in_recipes?: boolean;
          vat_confirmed_at?: string | null;
          vat_rate?: number;
        };
        Relationships: [
          {
            foreignKeyName: "ingredient_categories_parent_fkey";
            columns: ["parent_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "ingredient_categories";
            referencedColumns: ["id", "group_id"];
          },
        ];
      };
      ingredient_media: {
        Row: {
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          group_id: string;
          id: string;
          ingredient_id: string;
          storage_path: string;
          updated_at: string;
          updated_by: string | null;
        };
        ComputedFields: never;
        Insert: {
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id: string;
          id?: string;
          ingredient_id: string;
          storage_path: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Update: {
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id?: string;
          id?: string;
          ingredient_id?: string;
          storage_path?: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Relationships: [
          {
            foreignKeyName: "ingredient_media_ingredient_fkey";
            columns: ["ingredient_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "ingredients";
            referencedColumns: ["id", "group_id"];
          },
        ];
      };
      ingredient_unit_conversions: {
        Row: {
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          factor: number;
          group_id: string;
          id: string;
          ingredient_id: string;
          kind: Database["catalog"]["Enums"]["conversion_kind"];
          measured_by: string | null;
          measured_on: string;
          notes: string | null;
          source: Database["catalog"]["Enums"]["data_source"];
          updated_at: string;
          updated_by: string | null;
        };
        ComputedFields: never;
        Insert: {
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          factor: number;
          group_id: string;
          id?: string;
          ingredient_id: string;
          kind: Database["catalog"]["Enums"]["conversion_kind"];
          measured_by?: string | null;
          measured_on: string;
          notes?: string | null;
          source: Database["catalog"]["Enums"]["data_source"];
          updated_at?: string;
          updated_by?: string | null;
        };
        Update: {
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          factor?: number;
          group_id?: string;
          id?: string;
          ingredient_id?: string;
          kind?: Database["catalog"]["Enums"]["conversion_kind"];
          measured_by?: string | null;
          measured_on?: string;
          notes?: string | null;
          source?: Database["catalog"]["Enums"]["data_source"];
          updated_at?: string;
          updated_by?: string | null;
        };
        Relationships: [
          {
            foreignKeyName: "ingredient_unit_conversions_ingredient_fkey";
            columns: ["ingredient_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "ingredients";
            referencedColumns: ["id", "group_id"];
          },
        ];
      };
      ingredient_yield_profiles: {
        Row: {
          approval_request_id: string | null;
          approved_at: string | null;
          approved_by: string | null;
          cleaning_yield: number;
          cooking_factor: number;
          created_at: string;
          created_by: string | null;
          cut: string | null;
          declared_no_loss: boolean;
          deleted_at: string | null;
          deleted_by: string | null;
          group_id: string;
          id: string;
          ingredient_id: string;
          method: string | null;
          notes: string | null;
          process_id: string;
          status: Database["catalog"]["Enums"]["yield_status"];
          supplier_id: string | null;
          updated_at: string;
          updated_by: string | null;
        };
        ComputedFields: never;
        Insert: {
          approval_request_id?: string | null;
          approved_at?: string | null;
          approved_by?: string | null;
          cleaning_yield: number;
          cooking_factor: number;
          created_at?: string;
          created_by?: string | null;
          cut?: string | null;
          declared_no_loss?: boolean;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id: string;
          id?: string;
          ingredient_id: string;
          method?: string | null;
          notes?: string | null;
          process_id: string;
          status?: Database["catalog"]["Enums"]["yield_status"];
          supplier_id?: string | null;
          updated_at?: string;
          updated_by?: string | null;
        };
        Update: {
          approval_request_id?: string | null;
          approved_at?: string | null;
          approved_by?: string | null;
          cleaning_yield?: number;
          cooking_factor?: number;
          created_at?: string;
          created_by?: string | null;
          cut?: string | null;
          declared_no_loss?: boolean;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id?: string;
          id?: string;
          ingredient_id?: string;
          method?: string | null;
          notes?: string | null;
          process_id?: string;
          status?: Database["catalog"]["Enums"]["yield_status"];
          supplier_id?: string | null;
          updated_at?: string;
          updated_by?: string | null;
        };
        Relationships: [
          {
            foreignKeyName: "ingredient_yield_profiles_ingredient_fkey";
            columns: ["ingredient_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "ingredients";
            referencedColumns: ["id", "group_id"];
          },
          {
            foreignKeyName: "ingredient_yield_profiles_process_fkey";
            columns: ["process_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "yield_processes";
            referencedColumns: ["id", "group_id"];
          },
          {
            foreignKeyName: "ingredient_yield_profiles_supplier_fkey";
            columns: ["supplier_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "suppliers";
            referencedColumns: ["id", "group_id"];
          },
        ];
      };
      ingredient_yield_tests: {
        Row: {
          after_cooking_weight: number | null;
          before_cooking_weight: number | null;
          clean_weight: number | null;
          created_at: string;
          created_by: string | null;
          cut: string | null;
          discard_weight: number | null;
          gross_weight: number | null;
          group_id: string;
          id: string;
          ingredient_id: string;
          notes: string | null;
          process_id: string;
          responsible: string | null;
          restaurant_id: string;
          samples: number;
          supplier_id: string | null;
          tested_on: string;
        };
        ComputedFields: never;
        Insert: {
          after_cooking_weight?: number | null;
          before_cooking_weight?: number | null;
          clean_weight?: number | null;
          created_at?: string;
          created_by?: string | null;
          cut?: string | null;
          discard_weight?: number | null;
          gross_weight?: number | null;
          group_id: string;
          id?: string;
          ingredient_id: string;
          notes?: string | null;
          process_id: string;
          responsible?: string | null;
          restaurant_id: string;
          samples?: number;
          supplier_id?: string | null;
          tested_on: string;
        };
        Update: {
          after_cooking_weight?: number | null;
          before_cooking_weight?: number | null;
          clean_weight?: number | null;
          created_at?: string;
          created_by?: string | null;
          cut?: string | null;
          discard_weight?: number | null;
          gross_weight?: number | null;
          group_id?: string;
          id?: string;
          ingredient_id?: string;
          notes?: string | null;
          process_id?: string;
          responsible?: string | null;
          restaurant_id?: string;
          samples?: number;
          supplier_id?: string | null;
          tested_on?: string;
        };
        Relationships: [
          {
            foreignKeyName: "ingredient_yield_tests_ingredient_fkey";
            columns: ["ingredient_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "ingredients";
            referencedColumns: ["id", "group_id"];
          },
          {
            foreignKeyName: "ingredient_yield_tests_process_fkey";
            columns: ["process_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "yield_processes";
            referencedColumns: ["id", "group_id"];
          },
          {
            foreignKeyName: "ingredient_yield_tests_supplier_fkey";
            columns: ["supplier_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "suppliers";
            referencedColumns: ["id", "group_id"];
          },
        ];
      };
      ingredients: {
        Row: {
          category_id: string;
          code: string;
          costing_unit_id: string | null;
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          group_id: string;
          id: string;
          is_active: boolean;
          name: string;
          notes: string | null;
          purchase_unit_id: string | null;
          recipe_unit_id: string;
          requires_thawing: boolean;
          storage_unit_id: string | null;
          updated_at: string;
          updated_by: string | null;
        };
        ComputedFields: never;
        Insert: {
          category_id: string;
          code: string;
          costing_unit_id?: string | null;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id: string;
          id?: string;
          is_active?: boolean;
          name: string;
          notes?: string | null;
          purchase_unit_id?: string | null;
          recipe_unit_id: string;
          requires_thawing?: boolean;
          storage_unit_id?: string | null;
          updated_at?: string;
          updated_by?: string | null;
        };
        Update: {
          category_id?: string;
          code?: string;
          costing_unit_id?: string | null;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id?: string;
          id?: string;
          is_active?: boolean;
          name?: string;
          notes?: string | null;
          purchase_unit_id?: string | null;
          recipe_unit_id?: string;
          requires_thawing?: boolean;
          storage_unit_id?: string | null;
          updated_at?: string;
          updated_by?: string | null;
        };
        Relationships: [
          {
            foreignKeyName: "ingredients_category_fkey";
            columns: ["category_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "ingredient_categories";
            referencedColumns: ["id", "group_id"];
          },
          {
            foreignKeyName: "ingredients_costing_unit_id_fkey";
            columns: ["costing_unit_id"];
            isOneToOne: false;
            referencedRelation: "units";
            referencedColumns: ["id"];
          },
          {
            foreignKeyName: "ingredients_purchase_unit_id_fkey";
            columns: ["purchase_unit_id"];
            isOneToOne: false;
            referencedRelation: "units";
            referencedColumns: ["id"];
          },
          {
            foreignKeyName: "ingredients_recipe_unit_id_fkey";
            columns: ["recipe_unit_id"];
            isOneToOne: false;
            referencedRelation: "units";
            referencedColumns: ["id"];
          },
          {
            foreignKeyName: "ingredients_storage_unit_id_fkey";
            columns: ["storage_unit_id"];
            isOneToOne: false;
            referencedRelation: "units";
            referencedColumns: ["id"];
          },
        ];
      };
      kitchen_equipment: {
        Row: {
          capacity: number | null;
          capacity_label: string | null;
          capacity_unit_id: string | null;
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          group_id: string;
          id: string;
          is_active: boolean;
          name: string;
          updated_at: string;
          updated_by: string | null;
        };
        ComputedFields: never;
        Insert: {
          capacity?: number | null;
          capacity_label?: string | null;
          capacity_unit_id?: string | null;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id: string;
          id?: string;
          is_active?: boolean;
          name: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Update: {
          capacity?: number | null;
          capacity_label?: string | null;
          capacity_unit_id?: string | null;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id?: string;
          id?: string;
          is_active?: boolean;
          name?: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Relationships: [
          {
            foreignKeyName: "kitchen_equipment_capacity_unit_id_fkey";
            columns: ["capacity_unit_id"];
            isOneToOne: false;
            referencedRelation: "units";
            referencedColumns: ["id"];
          },
        ];
      };
      kitchen_sectors: {
        Row: {
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          group_id: string;
          id: string;
          is_active: boolean;
          name: string;
          updated_at: string;
          updated_by: string | null;
        };
        ComputedFields: never;
        Insert: {
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id: string;
          id?: string;
          is_active?: boolean;
          name: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Update: {
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id?: string;
          id?: string;
          is_active?: boolean;
          name?: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Relationships: [];
      };
      kitchen_stations: {
        Row: {
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          group_id: string;
          id: string;
          is_active: boolean;
          name: string;
          updated_at: string;
          updated_by: string | null;
        };
        ComputedFields: never;
        Insert: {
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id: string;
          id?: string;
          is_active?: boolean;
          name: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Update: {
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id?: string;
          id?: string;
          is_active?: boolean;
          name?: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Relationships: [];
      };
      practical_measures: {
        Row: {
          content: number;
          content_unit_id: string;
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          group_id: string;
          id: string;
          is_active: boolean;
          name: string;
          updated_at: string;
          updated_by: string | null;
          usage_note: string | null;
        };
        ComputedFields: never;
        Insert: {
          content: number;
          content_unit_id: string;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id: string;
          id?: string;
          is_active?: boolean;
          name: string;
          updated_at?: string;
          updated_by?: string | null;
          usage_note?: string | null;
        };
        Update: {
          content?: number;
          content_unit_id?: string;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id?: string;
          id?: string;
          is_active?: boolean;
          name?: string;
          updated_at?: string;
          updated_by?: string | null;
          usage_note?: string | null;
        };
        Relationships: [
          {
            foreignKeyName: "practical_measures_content_unit_id_fkey";
            columns: ["content_unit_id"];
            isOneToOne: false;
            referencedRelation: "units";
            referencedColumns: ["id"];
          },
        ];
      };
      purchase_products: {
        Row: {
          billed_by_weight: boolean;
          brand_name: string | null;
          code: string;
          content_per_unit: number;
          content_unit_id: string;
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          description: string;
          estimated_weight_per_unit: number | null;
          group_id: string;
          id: string;
          ingredient_id: string;
          is_active: boolean;
          notes: string | null;
          package_unit_id: string;
          supplier_id: string | null;
          supplier_sku: string | null;
          units_per_package: number;
          updated_at: string;
          updated_by: string | null;
        };
        ComputedFields: never;
        Insert: {
          billed_by_weight?: boolean;
          brand_name?: string | null;
          code: string;
          content_per_unit: number;
          content_unit_id: string;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          description: string;
          estimated_weight_per_unit?: number | null;
          group_id: string;
          id?: string;
          ingredient_id: string;
          is_active?: boolean;
          notes?: string | null;
          package_unit_id: string;
          supplier_id?: string | null;
          supplier_sku?: string | null;
          units_per_package?: number;
          updated_at?: string;
          updated_by?: string | null;
        };
        Update: {
          billed_by_weight?: boolean;
          brand_name?: string | null;
          code?: string;
          content_per_unit?: number;
          content_unit_id?: string;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          description?: string;
          estimated_weight_per_unit?: number | null;
          group_id?: string;
          id?: string;
          ingredient_id?: string;
          is_active?: boolean;
          notes?: string | null;
          package_unit_id?: string;
          supplier_id?: string | null;
          supplier_sku?: string | null;
          units_per_package?: number;
          updated_at?: string;
          updated_by?: string | null;
        };
        Relationships: [
          {
            foreignKeyName: "purchase_products_content_unit_id_fkey";
            columns: ["content_unit_id"];
            isOneToOne: false;
            referencedRelation: "units";
            referencedColumns: ["id"];
          },
          {
            foreignKeyName: "purchase_products_ingredient_fkey";
            columns: ["ingredient_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "ingredients";
            referencedColumns: ["id", "group_id"];
          },
          {
            foreignKeyName: "purchase_products_package_unit_id_fkey";
            columns: ["package_unit_id"];
            isOneToOne: false;
            referencedRelation: "units";
            referencedColumns: ["id"];
          },
          {
            foreignKeyName: "purchase_products_supplier_fkey";
            columns: ["supplier_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "suppliers";
            referencedColumns: ["id", "group_id"];
          },
        ];
      };
      suppliers: {
        Row: {
          address: string | null;
          admin_contact: string | null;
          city: string | null;
          code: string;
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          email: string | null;
          group_id: string;
          id: string;
          is_active: boolean;
          is_internal: boolean;
          name: string;
          notes: string | null;
          phone: string | null;
          sales_contact: string | null;
          tax_id: string | null;
          trade_name: string | null;
          updated_at: string;
          updated_by: string | null;
          vat_condition: Database["org"]["Enums"]["vat_condition"] | null;
          whatsapp: string | null;
        };
        ComputedFields: never;
        Insert: {
          address?: string | null;
          admin_contact?: string | null;
          city?: string | null;
          code: string;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          email?: string | null;
          group_id: string;
          id?: string;
          is_active?: boolean;
          is_internal?: boolean;
          name: string;
          notes?: string | null;
          phone?: string | null;
          sales_contact?: string | null;
          tax_id?: string | null;
          trade_name?: string | null;
          updated_at?: string;
          updated_by?: string | null;
          vat_condition?: Database["org"]["Enums"]["vat_condition"] | null;
          whatsapp?: string | null;
        };
        Update: {
          address?: string | null;
          admin_contact?: string | null;
          city?: string | null;
          code?: string;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          email?: string | null;
          group_id?: string;
          id?: string;
          is_active?: boolean;
          is_internal?: boolean;
          name?: string;
          notes?: string | null;
          phone?: string | null;
          sales_contact?: string | null;
          tax_id?: string | null;
          trade_name?: string | null;
          updated_at?: string;
          updated_by?: string | null;
          vat_condition?: Database["org"]["Enums"]["vat_condition"] | null;
          whatsapp?: string | null;
        };
        Relationships: [];
      };
      unit_conversions: {
        Row: {
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          factor: number;
          from_unit_id: string;
          id: string;
          to_unit_id: string;
          updated_at: string;
          updated_by: string | null;
        };
        ComputedFields: never;
        Insert: {
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          factor: number;
          from_unit_id: string;
          id?: string;
          to_unit_id: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Update: {
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          factor?: number;
          from_unit_id?: string;
          id?: string;
          to_unit_id?: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Relationships: [
          {
            foreignKeyName: "unit_conversions_from_unit_id_fkey";
            columns: ["from_unit_id"];
            isOneToOne: false;
            referencedRelation: "units";
            referencedColumns: ["id"];
          },
          {
            foreignKeyName: "unit_conversions_to_unit_id_fkey";
            columns: ["to_unit_id"];
            isOneToOne: false;
            referencedRelation: "units";
            referencedColumns: ["id"];
          },
        ];
      };
      units: {
        Row: {
          abbreviation: string;
          code: string;
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          dimension: Database["catalog"]["Enums"]["dimension"];
          id: string;
          is_base: boolean;
          long_name: string;
          name: string;
          updated_at: string;
          updated_by: string | null;
        };
        ComputedFields: never;
        Insert: {
          abbreviation: string;
          code: string;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          dimension: Database["catalog"]["Enums"]["dimension"];
          id?: string;
          is_base?: boolean;
          long_name: string;
          name: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Update: {
          abbreviation?: string;
          code?: string;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          dimension?: Database["catalog"]["Enums"]["dimension"];
          id?: string;
          is_base?: boolean;
          long_name?: string;
          name?: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Relationships: [];
      };
      yield_processes: {
        Row: {
          code: string;
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          group_id: string;
          id: string;
          name: string;
          updated_at: string;
          updated_by: string | null;
        };
        ComputedFields: never;
        Insert: {
          code: string;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id: string;
          id?: string;
          name: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Update: {
          code?: string;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id?: string;
          id?: string;
          name?: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Relationships: [];
      };
    };
    Views: {
      [_ in never]: never;
    };
    Functions: {
      apply_requires_thawing: { Args: { p_request_id: string }; Returns: undefined };
      apply_yield_profile: { Args: { p_request_id: string }; Returns: undefined };
      approved_yield: {
        Args: {
          p_cut: string;
          p_ingredient_id: string;
          p_process_id: string;
          p_supplier_id: string;
        };
        Returns: {
          cleaning_yield: number;
          cooking_factor: number;
          declared_no_loss: boolean;
          profile_id: string;
        }[];
      };
      archive_category: { Args: { p_id: string; p_reason: string }; Returns: undefined };
      archive_unit: {
        Args: { p_group_id: string; p_reason: string; p_unit_id: string };
        Returns: undefined;
      };
      archive_yield_process: { Args: { p_id: string; p_reason: string }; Returns: undefined };
      can_manage_list: {
        Args: { p_group_id: string; p_list: Database["catalog"]["Enums"]["settings_list"] };
        Returns: boolean;
      };
      can_manage_photo: { Args: { p_name: string }; Returns: boolean };
      can_see_lists: { Args: { p_group_id: string }; Returns: boolean };
      cannot_archive_item: {
        Args: { p_id: string; p_list: Database["catalog"]["Enums"]["settings_list"] };
        Returns: string;
      };
      category_first_word: { Args: { p_name: string }; Returns: string };
      category_group: { Args: { p_category_id: string }; Returns: string };
      category_match_name: { Args: { p_name: string }; Returns: string };
      category_usage: {
        Args: Record<PropertyKey, never>;
        Returns: {
          category_id: string;
          ingredients: number;
        }[];
      };
      category_used_in_recipes: { Args: { p_category_id: string }; Returns: boolean };
      check_ingredient_products: {
        Args: { p_action: string; p_ingredient_id: string };
        Returns: undefined;
      };
      check_supplier_sku: {
        Args: { p_group_id: string; p_product_id: string; p_sku: string; p_supplier_id: string };
        Returns: string;
      };
      code_format: {
        Args: { p_number: number; p_prefix: string; p_width: number };
        Returns: string;
      };
      code_highest: { Args: { p_group_id: string; p_prefix: string }; Returns: number };
      code_message: {
        Args: { p_code: string; p_expected: string; p_what: string };
        Returns: string;
      };
      code_taken: { Args: { p_code: string; p_group_id: string }; Returns: boolean };
      convert_quantity: {
        Args: {
          p_from_unit_id: string;
          p_ingredient_id: string;
          p_quantity: number;
          p_to_unit_id: string;
        };
        Returns: {
          quantity: number;
          status: string;
        }[];
      };
      costing_yield: {
        Args: {
          p_cut: string;
          p_ingredient_id: string;
          p_process_id: string;
          p_supplier_id: string;
        };
        Returns: {
          cleaning_yield: number;
          cooking_factor: number;
          profile_id: string;
          thawing_yield: number;
        }[];
      };
      create_category: {
        Args: { p_group_id: string; p_name: string; p_parent_id?: string; p_reason: string };
        Returns: string;
      };
      create_ingredient: {
        Args: {
          p_category_id: string;
          p_details: Json;
          p_expected_code?: string;
          p_group_id: string;
          p_name: string;
          p_reason: string;
          p_recipe_unit: string;
        };
        Returns: Json;
      };
      create_purchase_product: {
        Args: {
          p_code: string;
          p_content_per_unit: number;
          p_content_unit: string;
          p_description: string;
          p_details: Json;
          p_ingredient_id: string;
          p_package_unit: string;
          p_reason: string;
          p_units_per_package: number;
        };
        Returns: string;
      };
      create_supplier: {
        Args: {
          p_code: string;
          p_details: Json;
          p_group_id: string;
          p_name: string;
          p_reason: string;
        };
        Returns: string;
      };
      create_unit: {
        Args: {
          p_abbreviation: string;
          p_code: string;
          p_dimension: Database["catalog"]["Enums"]["dimension"];
          p_factor?: number;
          p_group_id: string;
          p_long_name: string;
          p_reason: string;
        };
        Returns: string;
      };
      create_yield_process: {
        Args: { p_code: string; p_group_id: string; p_name: string; p_reason: string };
        Returns: string;
      };
      default_category_icon: {
        Args: { p_code: string };
        Returns: Database["catalog"]["Enums"]["category_icon"];
      };
      free_category_code: {
        Args: { p_name: string; p_prefix: string; p_taken: string[] };
        Returns: string;
      };
      group_yield_alert_pct: { Args: { p_group_id: string }; Returns: number };
      ingredient_code_prefix: { Args: { p_category_id: string }; Returns: string };
      ingredient_group: { Args: { p_ingredient_id: string }; Returns: string };
      ingredient_sheet_stamp_internal: { Args: { p_id: string }; Returns: string };
      ingredient_sheet_state: { Args: { p_id: string }; Returns: Json };
      ingredient_unit_options: {
        Args: { p_ids: string[] };
        Returns: {
          dimension: Database["catalog"]["Enums"]["dimension"];
          has_density: boolean;
          has_unit_weight: boolean;
          ingredient_id: string;
        }[];
      };
      ingredient_usage: {
        Args: { p_ingredient_id: string };
        Returns: {
          code: string;
          name: string;
          recipe_id: string;
          status: Database["core"]["Enums"]["version_status"];
          version_number: number;
        }[];
      };
      ingredient_used_in_recipes: { Args: { p_ingredient_id: string }; Returns: boolean };
      install_default_lists: { Args: { p_group_id: string }; Returns: undefined };
      install_kitchen_stations: { Args: { p_group_id: string }; Returns: undefined };
      item_is_live: {
        Args: { p_id: string; p_list: Database["catalog"]["Enums"]["settings_list"] };
        Returns: boolean;
      };
      list_item_id: {
        Args: {
          p_group_id: string;
          p_list: Database["catalog"]["Enums"]["settings_list"];
          p_name: string;
        };
        Returns: string;
      };
      list_item_name: {
        Args: {
          p_group_id: string;
          p_id: string;
          p_list: Database["catalog"]["Enums"]["settings_list"];
        };
        Returns: string;
      };
      list_key: { Args: { p_name: string }; Returns: string };
      manageable_photo_folders: { Args: Record<PropertyKey, never>; Returns: string[] };
      missing_conversion: {
        Args: { p_content_unit_id: string; p_ingredient_id: string };
        Returns: string;
      };
      next_code: {
        Args: { p_group_id: string; p_prefix: string; p_width: number };
        Returns: string;
      };
      next_product_code: { Args: { p_ingredient_id: string }; Returns: string };
      notify_yield_deviation: { Args: { p_test_id: string }; Returns: undefined };
      peek_code: {
        Args: { p_group_id: string; p_prefix: string; p_width: number };
        Returns: string;
      };
      photo_ingredient_id: { Args: { p_name: string }; Returns: string };
      preview_ingredient_code: { Args: { p_category_id: string }; Returns: string };
      process_usage: {
        Args: Record<PropertyKey, never>;
        Returns: {
          process_id: string;
          standards: number;
        }[];
      };
      propose_waste: {
        Args: {
          p_cleaning_loss?: number;
          p_declared_no_loss: boolean;
          p_ingredient_id: string;
          p_method: string;
          p_reason: string;
          p_thawing_loss?: number;
        };
        Returns: Json;
      };
      propose_yield_standard: {
        Args: {
          p_cleaning_yield: number;
          p_cooking_factor: number;
          p_cut: string;
          p_declared_no_loss: boolean;
          p_ingredient_id: string;
          p_method: string;
          p_process_id: string;
          p_reason: string;
          p_supplier_id?: string;
        };
        Returns: string;
      };
      purchase_product_has_prices_internal: { Args: { p_id: string }; Returns: boolean };
      quick_ingredient: {
        Args: {
          p_category_id: string;
          p_group_id: string;
          p_name: string;
          p_reason: string;
          p_recipe_unit: string;
        };
        Returns: Json;
      };
      raise_friendly: {
        Args: { p_constraint: string; p_message: string; p_state: string };
        Returns: undefined;
      };
      record_yield_test: {
        Args: {
          p_details: Json;
          p_ingredient_id: string;
          p_measures: Json;
          p_process_id: string;
          p_reason: string;
          p_restaurant_id: string;
          p_tested_on: string;
        };
        Returns: string;
      };
      remove_ingredient_photo: {
        Args: { p_ingredient_id: string; p_reason: string };
        Returns: Json;
      };
      rename_category: {
        Args: { p_id: string; p_name: string; p_reason: string };
        Returns: undefined;
      };
      rename_yield_process: {
        Args: { p_id: string; p_name: string; p_reason: string };
        Returns: undefined;
      };
      require_name: { Args: { p_name: string }; Returns: undefined };
      restore_item: {
        Args: {
          p_group_id: string;
          p_id: string;
          p_list: Database["catalog"]["Enums"]["settings_list"];
        };
        Returns: undefined;
      };
      save_ingredient_sheet: {
        Args: {
          p_aliases: string[];
          p_allergens: Json;
          p_conversions: Json;
          p_data: Json;
          p_expected_stamp: string;
          p_id: string;
          p_reason: string;
          p_requires_thawing: boolean;
        };
        Returns: Json;
      };
      save_settings_list: {
        Args: {
          p_expected_stamp: string;
          p_group_id: string;
          p_items: Json;
          p_list: Database["catalog"]["Enums"]["settings_list"];
          p_reason: string;
        };
        Returns: Json;
      };
      search_components: {
        Args: { p_limit?: number; p_query: string };
        Returns: {
          code: string;
          id: string;
          kind: string;
          matched: string;
          name: string;
          score: number;
          unit: string;
        }[];
      };
      set_aliases: {
        Args: { p_aliases: string[]; p_ingredient_id: string; p_reason: string };
        Returns: undefined;
      };
      set_allergen_status: {
        Args: {
          p_allergen_id: string;
          p_ingredient_id: string;
          p_reason: string;
          p_source: Database["catalog"]["Enums"]["data_source"];
          p_status: Database["catalog"]["Enums"]["allergen_status"];
        };
        Returns: undefined;
      };
      set_category_stale_days: {
        Args: { p_category_id: string; p_days: number; p_reason: string };
        Returns: undefined;
      };
      set_ingredient_active: {
        Args: { p_active: boolean; p_id: string; p_reason: string };
        Returns: undefined;
      };
      set_ingredient_photo: {
        Args: { p_ingredient_id: string; p_reason: string; p_storage_path: string };
        Returns: Json;
      };
      set_requires_thawing: {
        Args: { p_ingredient_id: string; p_reason: string; p_value: boolean };
        Returns: Json;
      };
      set_unit_conversion: {
        Args: {
          p_factor: number;
          p_ingredient_id: string;
          p_kind: Database["catalog"]["Enums"]["conversion_kind"];
          p_measured_by: string;
          p_measured_on: string;
          p_reason: string;
          p_source: Database["catalog"]["Enums"]["data_source"];
        };
        Returns: undefined;
      };
      settings_list: {
        Args: { p_group_id: string; p_list: Database["catalog"]["Enums"]["settings_list"] };
        Returns: Json;
      };
      settings_list_stamp: {
        Args: { p_group_id: string; p_list: Database["catalog"]["Enums"]["settings_list"] };
        Returns: string;
      };
      settings_lists: { Args: { p_group_id: string }; Returns: Json };
      similar_ingredients: {
        Args: { p_group_id: string; p_name: string };
        Returns: {
          code: string;
          dimension: Database["catalog"]["Enums"]["dimension"];
          id: string;
          name: string;
          unit: string;
        }[];
      };
      standard_yield: {
        Args: {
          p_cut?: string;
          p_ingredient_id: string;
          p_process_id: string;
          p_supplier_id?: string;
        };
        Returns: {
          cleaning_yield: number;
          cooking_factor: number;
          declared_no_loss: boolean;
          profile_id: string;
          status: string;
        }[];
      };
      thawing_change_pending: { Args: { p_ingredient_id: string }; Returns: boolean };
      thawing_factor: {
        Args: { p_ingredient_id: string; p_process_id: string; p_supplier_id: string };
        Returns: number;
      };
      to_base_quantity: {
        Args: { p_ingredient_id: string; p_quantity: number; p_unit_id: string };
        Returns: {
          base_quantity: number;
          base_unit: string;
          status: string;
        }[];
      };
      unit_id: { Args: { p_code: string }; Returns: string };
      unit_in_use: { Args: { p_unit_id: string }; Returns: boolean };
      update_ingredient: {
        Args: { p_changes: Json; p_id: string; p_reason: string };
        Returns: undefined;
      };
      update_purchase_product: {
        Args: { p_changes: Json; p_id: string; p_reason: string };
        Returns: undefined;
      };
      update_supplier: {
        Args: { p_changes: Json; p_id: string; p_reason: string };
        Returns: undefined;
      };
      visible_photo_paths: { Args: Record<PropertyKey, never>; Returns: string[] };
      yield_alert_threshold: { Args: { p_ingredient_id: string }; Returns: number };
      yield_deviation: {
        Args: { p_test_id: string };
        Returns: {
          cleaning_pct: number;
          cooking_pct: number;
          measured_cleaning: number;
          measured_cooking: number;
          standard_cleaning: number;
          standard_cooking: number;
        }[];
      };
      yield_process_group: { Args: { p_process_id: string }; Returns: string };
      yield_summary: {
        Args: { p_ingredient_id: string };
        Returns: {
          approved_at: string;
          cut: string;
          declared_no_loss: boolean;
          last_tested_on: string;
          measured_cleaning: number;
          measured_cooking: number;
          pending_proposals: number;
          process_id: string;
          process_name: string;
          standard_cleaning: number;
          standard_cooking: number;
          supplier_id: string;
          supplier_name: string;
          tests: number;
        }[];
      };
    };
    Enums: {
      allergen_status: "contains" | "may_contain" | "free_verified";
      category_icon:
        | "vegetable"
        | "meat"
        | "fish"
        | "dairy"
        | "flour"
        | "oil"
        | "herb"
        | "pantry"
        | "drink"
        | "cleaning"
        | "packaging"
        | "preparation"
        | "dish"
        | "dessert";
      conversion_kind: "density" | "unit_weight";
      data_source:
        | "manual"
        | "excel_import"
        | "measured"
        | "supplier"
        | "calculated"
        | "estimated"
        | "verified";
      dimension: "mass" | "volume" | "count" | "package";
      settings_list:
        | "ingredient_categories"
        | "recipe_categories"
        | "sectors"
        | "stations"
        | "equipment"
        | "measures"
        | "units"
        | "processes";
      yield_status: "draft" | "approved" | "superseded";
    };
    CompositeTypes: {
      [_ in never]: never;
    };
  };
  core: {
    Tables: {
      actors: {
        Row: {
          actor_type: Database["core"]["Enums"]["actor_type"];
          created_at: string;
          id: string;
        };
        ComputedFields: never;
        Insert: {
          actor_type?: Database["core"]["Enums"]["actor_type"];
          created_at?: string;
          id: string;
        };
        Update: {
          actor_type?: Database["core"]["Enums"]["actor_type"];
          created_at?: string;
          id?: string;
        };
        Relationships: [];
      };
      login_throttles: {
        Row: {
          email: string;
          failed_count: number;
          last_failed_at: string | null;
          locked_until: string | null;
          updated_at: string;
          window_started_at: string | null;
        };
        ComputedFields: never;
        Insert: {
          email: string;
          failed_count?: number;
          last_failed_at?: string | null;
          locked_until?: string | null;
          updated_at?: string;
          window_started_at?: string | null;
        };
        Update: {
          email?: string;
          failed_count?: number;
          last_failed_at?: string | null;
          locked_until?: string | null;
          updated_at?: string;
          window_started_at?: string | null;
        };
        Relationships: [];
      };
      notifications: {
        Row: {
          body: string | null;
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          group_id: string;
          id: string;
          kind: Database["core"]["Enums"]["notification_kind"];
          link: string | null;
          read_at: string | null;
          recipient_user_id: string;
          request_id: string | null;
          title: string;
          updated_at: string;
          updated_by: string | null;
        };
        ComputedFields: never;
        Insert: {
          body?: string | null;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id: string;
          id?: string;
          kind: Database["core"]["Enums"]["notification_kind"];
          link?: string | null;
          read_at?: string | null;
          recipient_user_id: string;
          request_id?: string | null;
          title: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Update: {
          body?: string | null;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id?: string;
          id?: string;
          kind?: Database["core"]["Enums"]["notification_kind"];
          link?: string | null;
          read_at?: string | null;
          recipient_user_id?: string;
          request_id?: string | null;
          title?: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Relationships: [
          {
            foreignKeyName: "notifications_created_by_fkey";
            columns: ["created_by"];
            isOneToOne: false;
            referencedRelation: "actors";
            referencedColumns: ["id"];
          },
          {
            foreignKeyName: "notifications_deleted_by_fkey";
            columns: ["deleted_by"];
            isOneToOne: false;
            referencedRelation: "actors";
            referencedColumns: ["id"];
          },
          {
            foreignKeyName: "notifications_recipient_user_id_fkey";
            columns: ["recipient_user_id"];
            isOneToOne: false;
            referencedRelation: "user_profiles";
            referencedColumns: ["id"];
          },
          {
            foreignKeyName: "notifications_updated_by_fkey";
            columns: ["updated_by"];
            isOneToOne: false;
            referencedRelation: "actors";
            referencedColumns: ["id"];
          },
        ];
      };
      permission_modules: {
        Row: {
          code: string;
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          id: string;
          name: string;
          sort_order: number;
          updated_at: string;
          updated_by: string | null;
        };
        ComputedFields: never;
        Insert: {
          code: string;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          id?: string;
          name: string;
          sort_order?: number;
          updated_at?: string;
          updated_by?: string | null;
        };
        Update: {
          code?: string;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          id?: string;
          name?: string;
          sort_order?: number;
          updated_at?: string;
          updated_by?: string | null;
        };
        Relationships: [
          {
            foreignKeyName: "permission_modules_created_by_fkey";
            columns: ["created_by"];
            isOneToOne: false;
            referencedRelation: "actors";
            referencedColumns: ["id"];
          },
          {
            foreignKeyName: "permission_modules_deleted_by_fkey";
            columns: ["deleted_by"];
            isOneToOne: false;
            referencedRelation: "actors";
            referencedColumns: ["id"];
          },
          {
            foreignKeyName: "permission_modules_updated_by_fkey";
            columns: ["updated_by"];
            isOneToOne: false;
            referencedRelation: "actors";
            referencedColumns: ["id"];
          },
        ];
      };
      permissions: {
        Row: {
          action: string;
          code: string;
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          description: string;
          id: string;
          is_sensitive: boolean;
          module: string;
          name: string | null;
          sort_order: number;
          updated_at: string;
          updated_by: string | null;
        };
        ComputedFields: never;
        Insert: {
          action: string;
          code: string;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          description: string;
          id?: string;
          is_sensitive?: boolean;
          module: string;
          name?: string | null;
          sort_order?: number;
          updated_at?: string;
          updated_by?: string | null;
        };
        Update: {
          action?: string;
          code?: string;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          description?: string;
          id?: string;
          is_sensitive?: boolean;
          module?: string;
          name?: string | null;
          sort_order?: number;
          updated_at?: string;
          updated_by?: string | null;
        };
        Relationships: [
          {
            foreignKeyName: "permissions_created_by_fkey";
            columns: ["created_by"];
            isOneToOne: false;
            referencedRelation: "actors";
            referencedColumns: ["id"];
          },
          {
            foreignKeyName: "permissions_deleted_by_fkey";
            columns: ["deleted_by"];
            isOneToOne: false;
            referencedRelation: "actors";
            referencedColumns: ["id"];
          },
          {
            foreignKeyName: "permissions_updated_by_fkey";
            columns: ["updated_by"];
            isOneToOne: false;
            referencedRelation: "actors";
            referencedColumns: ["id"];
          },
        ];
      };
      role_permissions: {
        Row: {
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          id: string;
          permission_id: string;
          role_id: string;
          updated_at: string;
          updated_by: string | null;
        };
        ComputedFields: never;
        Insert: {
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          id?: string;
          permission_id: string;
          role_id: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Update: {
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          id?: string;
          permission_id?: string;
          role_id?: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Relationships: [
          {
            foreignKeyName: "role_permissions_created_by_fkey";
            columns: ["created_by"];
            isOneToOne: false;
            referencedRelation: "actors";
            referencedColumns: ["id"];
          },
          {
            foreignKeyName: "role_permissions_deleted_by_fkey";
            columns: ["deleted_by"];
            isOneToOne: false;
            referencedRelation: "actors";
            referencedColumns: ["id"];
          },
          {
            foreignKeyName: "role_permissions_permission_id_fkey";
            columns: ["permission_id"];
            isOneToOne: false;
            referencedRelation: "permissions";
            referencedColumns: ["id"];
          },
          {
            foreignKeyName: "role_permissions_role_id_fkey";
            columns: ["role_id"];
            isOneToOne: false;
            referencedRelation: "roles";
            referencedColumns: ["id"];
          },
          {
            foreignKeyName: "role_permissions_updated_by_fkey";
            columns: ["updated_by"];
            isOneToOne: false;
            referencedRelation: "actors";
            referencedColumns: ["id"];
          },
        ];
      };
      roles: {
        Row: {
          code: string;
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          description: string | null;
          id: string;
          is_system: boolean;
          level: number | null;
          name: string;
          requires_mfa: boolean;
          updated_at: string;
          updated_by: string | null;
        };
        ComputedFields: never;
        Insert: {
          code: string;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          description?: string | null;
          id?: string;
          is_system?: boolean;
          level?: number | null;
          name: string;
          requires_mfa?: boolean;
          updated_at?: string;
          updated_by?: string | null;
        };
        Update: {
          code?: string;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          description?: string | null;
          id?: string;
          is_system?: boolean;
          level?: number | null;
          name?: string;
          requires_mfa?: boolean;
          updated_at?: string;
          updated_by?: string | null;
        };
        Relationships: [
          {
            foreignKeyName: "roles_created_by_fkey";
            columns: ["created_by"];
            isOneToOne: false;
            referencedRelation: "actors";
            referencedColumns: ["id"];
          },
          {
            foreignKeyName: "roles_deleted_by_fkey";
            columns: ["deleted_by"];
            isOneToOne: false;
            referencedRelation: "actors";
            referencedColumns: ["id"];
          },
          {
            foreignKeyName: "roles_updated_by_fkey";
            columns: ["updated_by"];
            isOneToOne: false;
            referencedRelation: "actors";
            referencedColumns: ["id"];
          },
        ];
      };
      service_accounts: {
        Row: {
          code: string;
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          description: string | null;
          id: string;
          name: string;
          owner_user_id: string;
          status: Database["core"]["Enums"]["account_status"];
          updated_at: string;
          updated_by: string | null;
        };
        ComputedFields: never;
        Insert: {
          code: string;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          description?: string | null;
          id: string;
          name: string;
          owner_user_id: string;
          status?: Database["core"]["Enums"]["account_status"];
          updated_at?: string;
          updated_by?: string | null;
        };
        Update: {
          code?: string;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          description?: string | null;
          id?: string;
          name?: string;
          owner_user_id?: string;
          status?: Database["core"]["Enums"]["account_status"];
          updated_at?: string;
          updated_by?: string | null;
        };
        Relationships: [
          {
            foreignKeyName: "service_accounts_created_by_fkey";
            columns: ["created_by"];
            isOneToOne: false;
            referencedRelation: "actors";
            referencedColumns: ["id"];
          },
          {
            foreignKeyName: "service_accounts_deleted_by_fkey";
            columns: ["deleted_by"];
            isOneToOne: false;
            referencedRelation: "actors";
            referencedColumns: ["id"];
          },
          {
            foreignKeyName: "service_accounts_id_fkey";
            columns: ["id"];
            isOneToOne: true;
            referencedRelation: "actors";
            referencedColumns: ["id"];
          },
          {
            foreignKeyName: "service_accounts_owner_user_id_fkey";
            columns: ["owner_user_id"];
            isOneToOne: false;
            referencedRelation: "user_profiles";
            referencedColumns: ["id"];
          },
          {
            foreignKeyName: "service_accounts_updated_by_fkey";
            columns: ["updated_by"];
            isOneToOne: false;
            referencedRelation: "actors";
            referencedColumns: ["id"];
          },
        ];
      };
      user_memberships: {
        Row: {
          brand_id: string | null;
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          ends_at: string | null;
          group_id: string;
          id: string;
          restaurant_id: string | null;
          starts_at: string;
          updated_at: string;
          updated_by: string | null;
          user_id: string;
        };
        ComputedFields: never;
        Insert: {
          brand_id?: string | null;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          ends_at?: string | null;
          group_id: string;
          id?: string;
          restaurant_id?: string | null;
          starts_at?: string;
          updated_at?: string;
          updated_by?: string | null;
          user_id: string;
        };
        Update: {
          brand_id?: string | null;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          ends_at?: string | null;
          group_id?: string;
          id?: string;
          restaurant_id?: string | null;
          starts_at?: string;
          updated_at?: string;
          updated_by?: string | null;
          user_id?: string;
        };
        Relationships: [
          {
            foreignKeyName: "user_memberships_created_by_fkey";
            columns: ["created_by"];
            isOneToOne: false;
            referencedRelation: "actors";
            referencedColumns: ["id"];
          },
          {
            foreignKeyName: "user_memberships_deleted_by_fkey";
            columns: ["deleted_by"];
            isOneToOne: false;
            referencedRelation: "actors";
            referencedColumns: ["id"];
          },
          {
            foreignKeyName: "user_memberships_updated_by_fkey";
            columns: ["updated_by"];
            isOneToOne: false;
            referencedRelation: "actors";
            referencedColumns: ["id"];
          },
          {
            foreignKeyName: "user_memberships_user_id_fkey";
            columns: ["user_id"];
            isOneToOne: false;
            referencedRelation: "user_profiles";
            referencedColumns: ["id"];
          },
        ];
      };
      user_profiles: {
        Row: {
          activated_at: string | null;
          area_id: string | null;
          created_at: string;
          created_by: string | null;
          deactivated_at: string | null;
          deactivated_by: string | null;
          deactivation_reason: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          email: string;
          first_name: string | null;
          id: string;
          invited_by: string | null;
          job_title: string | null;
          last_name: string | null;
          last_restaurant_id: string | null;
          last_seen_at: string | null;
          locked_until: string | null;
          status: Database["core"]["Enums"]["account_status"];
          suspended_at: string | null;
          suspended_by: string | null;
          suspension_reason: string | null;
          updated_at: string;
          updated_by: string | null;
          username: string | null;
        };
        ComputedFields: never;
        Insert: {
          activated_at?: string | null;
          area_id?: string | null;
          created_at?: string;
          created_by?: string | null;
          deactivated_at?: string | null;
          deactivated_by?: string | null;
          deactivation_reason?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          email: string;
          first_name?: string | null;
          id: string;
          invited_by?: string | null;
          job_title?: string | null;
          last_name?: string | null;
          last_restaurant_id?: string | null;
          last_seen_at?: string | null;
          locked_until?: string | null;
          status?: Database["core"]["Enums"]["account_status"];
          suspended_at?: string | null;
          suspended_by?: string | null;
          suspension_reason?: string | null;
          updated_at?: string;
          updated_by?: string | null;
          username?: string | null;
        };
        Update: {
          activated_at?: string | null;
          area_id?: string | null;
          created_at?: string;
          created_by?: string | null;
          deactivated_at?: string | null;
          deactivated_by?: string | null;
          deactivation_reason?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          email?: string;
          first_name?: string | null;
          id?: string;
          invited_by?: string | null;
          job_title?: string | null;
          last_name?: string | null;
          last_restaurant_id?: string | null;
          last_seen_at?: string | null;
          locked_until?: string | null;
          status?: Database["core"]["Enums"]["account_status"];
          suspended_at?: string | null;
          suspended_by?: string | null;
          suspension_reason?: string | null;
          updated_at?: string;
          updated_by?: string | null;
          username?: string | null;
        };
        Relationships: [
          {
            foreignKeyName: "user_profiles_created_by_fkey";
            columns: ["created_by"];
            isOneToOne: false;
            referencedRelation: "actors";
            referencedColumns: ["id"];
          },
          {
            foreignKeyName: "user_profiles_deactivated_by_fkey";
            columns: ["deactivated_by"];
            isOneToOne: false;
            referencedRelation: "actors";
            referencedColumns: ["id"];
          },
          {
            foreignKeyName: "user_profiles_deleted_by_fkey";
            columns: ["deleted_by"];
            isOneToOne: false;
            referencedRelation: "actors";
            referencedColumns: ["id"];
          },
          {
            foreignKeyName: "user_profiles_id_fkey";
            columns: ["id"];
            isOneToOne: true;
            referencedRelation: "actors";
            referencedColumns: ["id"];
          },
          {
            foreignKeyName: "user_profiles_invited_by_fkey";
            columns: ["invited_by"];
            isOneToOne: false;
            referencedRelation: "actors";
            referencedColumns: ["id"];
          },
          {
            foreignKeyName: "user_profiles_suspended_by_fkey";
            columns: ["suspended_by"];
            isOneToOne: false;
            referencedRelation: "actors";
            referencedColumns: ["id"];
          },
          {
            foreignKeyName: "user_profiles_updated_by_fkey";
            columns: ["updated_by"];
            isOneToOne: false;
            referencedRelation: "actors";
            referencedColumns: ["id"];
          },
        ];
      };
      user_role_assignments: {
        Row: {
          brand_id: string | null;
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          group_id: string;
          id: string;
          restaurant_id: string | null;
          role_id: string;
          scope_type: Database["core"]["Enums"]["scope_type"];
          updated_at: string;
          updated_by: string | null;
          user_id: string;
          valid_from: string;
          valid_until: string | null;
        };
        ComputedFields: never;
        Insert: {
          brand_id?: string | null;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id: string;
          id?: string;
          restaurant_id?: string | null;
          role_id: string;
          scope_type: Database["core"]["Enums"]["scope_type"];
          updated_at?: string;
          updated_by?: string | null;
          user_id: string;
          valid_from?: string;
          valid_until?: string | null;
        };
        Update: {
          brand_id?: string | null;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id?: string;
          id?: string;
          restaurant_id?: string | null;
          role_id?: string;
          scope_type?: Database["core"]["Enums"]["scope_type"];
          updated_at?: string;
          updated_by?: string | null;
          user_id?: string;
          valid_from?: string;
          valid_until?: string | null;
        };
        Relationships: [
          {
            foreignKeyName: "user_role_assignments_created_by_fkey";
            columns: ["created_by"];
            isOneToOne: false;
            referencedRelation: "actors";
            referencedColumns: ["id"];
          },
          {
            foreignKeyName: "user_role_assignments_deleted_by_fkey";
            columns: ["deleted_by"];
            isOneToOne: false;
            referencedRelation: "actors";
            referencedColumns: ["id"];
          },
          {
            foreignKeyName: "user_role_assignments_role_id_fkey";
            columns: ["role_id"];
            isOneToOne: false;
            referencedRelation: "roles";
            referencedColumns: ["id"];
          },
          {
            foreignKeyName: "user_role_assignments_updated_by_fkey";
            columns: ["updated_by"];
            isOneToOne: false;
            referencedRelation: "actors";
            referencedColumns: ["id"];
          },
          {
            foreignKeyName: "user_role_assignments_user_id_fkey";
            columns: ["user_id"];
            isOneToOne: false;
            referencedRelation: "user_profiles";
            referencedColumns: ["id"];
          },
        ];
      };
    };
    Views: {
      [_ in never]: never;
    };
    Functions: {
      actor_grants: {
        Args: { p_permission: string };
        Returns: {
          brand_id: string;
          group_id: string;
          restaurant_id: string;
          scope_type: Database["core"]["Enums"]["scope_type"];
        }[];
      };
      actor_roles_snapshot: { Args: { p_actor_id: string }; Returns: Json };
      add_member: {
        Args: {
          p_brand_id?: string;
          p_group_id: string;
          p_reason: string;
          p_restaurant_id?: string;
          p_user_id: string;
        };
        Returns: Json;
      };
      apply_governance_status: { Args: { p_request_id: string }; Returns: undefined };
      apply_permission_matrix: {
        Args: { p_changes: Json; p_group_id: string; p_reason: string };
        Returns: Json;
      };
      apply_reactivation: { Args: { p_request_id: string }; Returns: undefined };
      apply_role_assignment: { Args: { p_request_id: string }; Returns: undefined };
      apply_role_permission_change: { Args: { p_request_id: string }; Returns: undefined };
      apply_role_revocation: { Args: { p_request_id: string }; Returns: undefined };
      assign_role: {
        Args: {
          p_brand_id?: string;
          p_group_id: string;
          p_reason?: string;
          p_restaurant_id?: string;
          p_role_code: string;
          p_scope_type: Database["core"]["Enums"]["scope_type"];
          p_user_id: string;
          p_valid_until?: string;
        };
        Returns: Json;
      };
      assignment_unit_open: {
        Args: { p_brand_id: string; p_restaurant_id: string };
        Returns: boolean;
      };
      audit_export: {
        Args: {
          p_actor_id?: string;
          p_brand_id?: string;
          p_from?: string;
          p_limit?: number;
          p_module?: string;
          p_record_id?: string;
          p_restaurant_id?: string;
          p_to?: string;
        };
        Returns: {
          action: string;
          actor_name: string;
          actor_role_code: string;
          field: string;
          module: string;
          new_value: string;
          occurred_at: string;
          old_value: string;
          operation_id: string;
          place_name: string;
          reason: string;
          record_id: string;
          source: string;
          table_name: string;
        }[];
      };
      audit_history: {
        Args: {
          p_actor_id?: string;
          p_before?: number;
          p_brand_id?: string;
          p_critical_only?: boolean;
          p_from?: string;
          p_limit?: number;
          p_module?: string;
          p_record_id?: string;
          p_restaurant_id?: string;
          p_to?: string;
        };
        Returns: {
          action: string;
          actor_name: string;
          actor_role_code: string;
          changed_fields: string[];
          module: string;
          new_values: Json;
          occurred_at: string;
          old_values: Json;
          place_name: string;
          reason: string;
          record_id: string;
          sequence_number: number;
          source: string;
          table_name: string;
          table_schema: string;
        }[];
      };
      audit_scope_events: {
        Args: {
          p_actor_id: string;
          p_after: number;
          p_before: number;
          p_bids: string[];
          p_from: string;
          p_gids: string[];
          p_limit: number;
          p_module: string;
          p_record_id: string;
          p_rids: string[];
          p_tables: string[];
          p_to: string;
        };
        Returns: Database["audit"]["Tables"]["audit_events"]["Row"][];
        SetofOptions: {
          from: "*";
          to: "audit_events";
          isOneToOne: false;
          isSetofReturn: true;
        };
      };
      audit_sequence_bounds: {
        Args: { p_from: string; p_to: string };
        Returns: Record<string, unknown>;
      };
      can_administer_user: { Args: { p_user_id: string }; Returns: boolean };
      can_invite: {
        Args: {
          p_brand_id?: string;
          p_email?: string;
          p_group_id: string;
          p_restaurant_id?: string;
          p_scope_type: Database["core"]["Enums"]["scope_type"];
        };
        Returns: Json;
      };
      can_see_costs: {
        Args: { p_brand_id: string; p_group_id: string; p_restaurant_id: string };
        Returns: boolean;
      };
      can_view_scope: {
        Args: {
          p_brand_id?: string;
          p_group_id: string;
          p_permission: string;
          p_restaurant_id?: string;
          p_scope_type: Database["core"]["Enums"]["scope_type"];
        };
        Returns: boolean;
      };
      can_view_user: { Args: { p_user_id: string }; Returns: boolean };
      cannot_act_on_user: { Args: { p_permission: string; p_user_id: string }; Returns: string };
      cannot_edit_user: { Args: { p_permission: string; p_user_id: string }; Returns: string };
      cannot_place_user: { Args: { p_user_id: string }; Returns: string };
      check_person_name: {
        Args: { p_first_name: string; p_last_name: string };
        Returns: undefined;
      };
      check_person_separation: {
        Args: { p_group_id: string; p_role_id: string; p_user_id: string };
        Returns: undefined;
      };
      check_role_permission_change: {
        Args: { p_grant: boolean; p_permission_code: string; p_role_id: string };
        Returns: undefined;
      };
      check_scope: {
        Args: {
          p_brand_id: string;
          p_group_id: string;
          p_restaurant_id: string;
          p_scope_type: Database["core"]["Enums"]["scope_type"];
        };
        Returns: undefined;
      };
      close_user_sessions: { Args: { p_reason: string; p_user_id: string }; Returns: Json };
      current_aal: { Args: Record<PropertyKey, never>; Returns: string };
      current_actor_id: { Args: Record<PropertyKey, never>; Returns: string };
      current_actor_subject: { Args: Record<PropertyKey, never>; Returns: string };
      current_session_ok: { Args: Record<PropertyKey, never>; Returns: boolean };
      custom_access_token_hook: { Args: { event: Json }; Returns: Json };
      deny: {
        Args: {
          p_brand_id?: string;
          p_details?: Json;
          p_group_id?: string;
          p_operation: string;
          p_reason: string;
          p_restaurant_id?: string;
          p_target_user_id?: string;
        };
        Returns: Json;
      };
      disable_user: { Args: { p_reason: string; p_user_id: string }; Returns: Json };
      display_name: { Args: { p_user_id: string }; Returns: string };
      governance_workflow: { Args: { p_action: string; p_user_id: string }; Returns: string };
      group_governance_gap: {
        Args: { p_group_id: string; p_without_assignment: string; p_without_user: string };
        Returns: string;
      };
      has_hidden_characters: { Args: { p_text: string }; Returns: boolean };
      has_permission: { Args: { p_permission: string; p_restaurant_id: string }; Returns: boolean };
      has_permission_anywhere: { Args: { p_permission: string }; Returns: boolean };
      has_permission_for_scope: {
        Args: {
          p_brand_id?: string;
          p_group_id: string;
          p_permission: string;
          p_restaurant_id?: string;
          p_scope_type: Database["core"]["Enums"]["scope_type"];
        };
        Returns: boolean;
      };
      has_permission_in_brand: {
        Args: { p_brand_id: string; p_permission: string };
        Returns: boolean;
      };
      has_permission_in_group: {
        Args: { p_group_id: string; p_permission: string };
        Returns: boolean;
      };
      has_permission_in_group_any_scope: {
        Args: { p_group_id: string; p_permission: string };
        Returns: boolean;
      };
      has_role_for_scope: {
        Args: {
          p_brand_id?: string;
          p_group_id: string;
          p_restaurant_id?: string;
          p_role_codes: string[];
          p_scope_type: Database["core"]["Enums"]["scope_type"];
        };
        Returns: boolean;
      };
      hide_costs: { Args: { p_value: Json }; Returns: Json };
      hide_payment: {
        Args: { p_group_id: string; p_schema: string; p_table: string; p_value: Json };
        Returns: Json;
      };
      holds_group_role: {
        Args: { p_group_id: string; p_role_code: string; p_user_id: string };
        Returns: boolean;
      };
      is_assignment_current: {
        Args: { p_valid_from: string; p_valid_until: string };
        Returns: boolean;
      };
      is_meaningful_text: { Args: { p_text: string }; Returns: boolean };
      is_sensitive_role: { Args: { p_role_id: string }; Returns: boolean };
      lift_suspension: { Args: { p_reason: string; p_user_id: string }; Returns: Json };
      lock_group_roles: { Args: { p_group_id: string }; Returns: undefined };
      login_status: { Args: { p_email: string }; Returns: Json };
      mark_notifications_read: { Args: { p_ids?: string[] }; Returns: number };
      membership_covers: {
        Args: {
          p_brand_id?: string;
          p_except_membership_id?: string;
          p_group_id: string;
          p_restaurant_id?: string;
          p_scope_type: Database["core"]["Enums"]["scope_type"];
          p_user_id: string;
        };
        Returns: boolean;
      };
      missing_permissions_for_role: {
        Args: {
          p_brand_id: string;
          p_group_id: string;
          p_restaurant_id: string;
          p_role_id: string;
          p_scope_type: Database["core"]["Enums"]["scope_type"];
        };
        Returns: string[];
      };
      my_account: { Args: Record<PropertyKey, never>; Returns: Json };
      my_active_restaurant: { Args: Record<PropertyKey, never>; Returns: string };
      my_menu_permissions: {
        Args: { p_anywhere: string[]; p_group_wide: string[] };
        Returns: Json;
      };
      my_scopes: {
        Args: Record<PropertyKey, never>;
        Returns: {
          brand_code: string;
          brand_id: string;
          brand_name: string;
          restaurant_code: string;
          restaurant_id: string;
          restaurant_name: string;
        }[];
      };
      my_session: { Args: Record<PropertyKey, never>; Returns: Json };
      normalize_cuit: { Args: { p_tax_id: string }; Returns: string };
      permission_matrix: { Args: { p_group_id: string }; Returns: Json };
      permitted_brand_ids: { Args: { p_permission: string }; Returns: string[] };
      permitted_group_ids: { Args: { p_permission: string }; Returns: string[] };
      permitted_restaurant_ids: { Args: { p_permission: string }; Returns: string[] };
      record_failed_login: {
        Args: { p_email: string; p_ip?: string; p_user_agent?: string };
        Returns: Json;
      };
      request_governance_status: {
        Args: { p_action: string; p_reason: string; p_user_id: string };
        Returns: Json;
      };
      request_reactivation: { Args: { p_reason: string; p_user_id: string }; Returns: Json };
      request_role_permission_change: {
        Args: {
          p_grant: boolean;
          p_group_id: string;
          p_permission_code: string;
          p_reason: string;
          p_role_code: string;
        };
        Returns: Json;
      };
      restaurant_reachable: {
        Args: { p_permission: string; p_restaurant_id: string };
        Returns: boolean;
      };
      revoke_role: { Args: { p_assignment_id: string; p_reason: string }; Returns: Json };
      role_holders: { Args: { p_role_id: string }; Returns: Json };
      role_permission_codes: { Args: { p_role_id: string }; Returns: string[] };
      save_user_sheet: {
        Args: { p_changes: Json; p_expected_stamp: string; p_reason: string; p_user_id: string };
        Returns: Json;
      };
      set_active_restaurant: { Args: { p_restaurant_id?: string }; Returns: Json };
      set_change_context: { Args: { p_origin: string; p_reason: string }; Returns: undefined };
      suspend_user: { Args: { p_reason: string; p_user_id: string }; Returns: Json };
      system_health: {
        Args: Record<PropertyKey, never>;
        Returns: {
          backlog_count: number;
          backlog_since: string;
          code: string;
          every_seconds: number;
          grace_seconds: number;
          last_failed_at: string;
          last_message: string;
          last_ok_at: string;
          name: string;
          refreshed_at: string;
          registered: boolean;
          source: string;
          state: string;
        }[];
      };
      unlock_user: { Args: { p_reason: string; p_user_id: string }; Returns: Json };
      update_my_profile: { Args: { p_first_name: string; p_last_name: string }; Returns: Json };
      user_area_ids: { Args: { p_user_id: string }; Returns: string[] };
      user_detail: { Args: { p_user_id: string }; Returns: Json };
      user_group: { Args: { p_user_id: string }; Returns: string };
      user_has_permission_for_scope: {
        Args: {
          p_brand_id?: string;
          p_group_id: string;
          p_permission: string;
          p_restaurant_id?: string;
          p_scope_type: Database["core"]["Enums"]["scope_type"];
          p_user_id: string;
        };
        Returns: boolean;
      };
      user_has_role_for_scope: {
        Args: {
          p_brand_id?: string;
          p_group_id: string;
          p_restaurant_id?: string;
          p_role_codes: string[];
          p_scope_type: Database["core"]["Enums"]["scope_type"];
          p_user_id: string;
        };
        Returns: boolean;
      };
      user_holds_permission_for_scope: {
        Args: {
          p_brand_id?: string;
          p_group_id: string;
          p_permission: string;
          p_restaurant_id?: string;
          p_scope_type: Database["core"]["Enums"]["scope_type"];
          p_user_id: string;
        };
        Returns: boolean;
      };
      user_missing_permissions_for_role: {
        Args: {
          p_brand_id: string;
          p_group_id: string;
          p_restaurant_id: string;
          p_role_id: string;
          p_scope_type: Database["core"]["Enums"]["scope_type"];
          p_user_id: string;
        };
        Returns: string[];
      };
      user_sheet_stamp_internal: { Args: { p_user_id: string }; Returns: string };
      user_sheet_state: { Args: { p_user_id: string }; Returns: Json };
      users_control_panel: {
        Args: {
          p_brand_id?: string;
          p_from?: string;
          p_module?: string;
          p_restaurant_id?: string;
          p_to?: string;
        };
        Returns: Json;
      };
      users_dashboard: {
        Args: {
          p_after_id?: string;
          p_after_key?: string;
          p_area_id?: string;
          p_brand_id?: string;
          p_limit?: number;
          p_restaurant_id?: string;
          p_role_code?: string;
          p_search?: string;
          p_status?: string;
          p_user_id?: string;
        };
        Returns: {
          area_name: string;
          email: string;
          first_name: string;
          id: string;
          job_title: string;
          last_name: string;
          last_seen_at: string;
          locked: boolean;
          roles: Json;
          sort_key: string;
          status: Database["core"]["Enums"]["account_status"];
        }[];
      };
      users_overview: { Args: { p_brand_id?: string; p_restaurant_id?: string }; Returns: Json };
      valid_cuit: { Args: { p_tax_id: string }; Returns: boolean };
      visible_assignment_ids: { Args: Record<PropertyKey, never>; Returns: string[] };
      visible_brand_ids: { Args: { p_permission: string }; Returns: string[] };
      visible_group_ids: { Args: { p_permission: string }; Returns: string[] };
      visible_user_ids: { Args: Record<PropertyKey, never>; Returns: string[] };
    };
    Enums: {
      account_status: "active" | "suspended" | "deactivated";
      actor_type: "user" | "service_account";
      notification_kind:
        | "approval_requested"
        | "recipe_changed"
        | "recipe_cost_changed"
        | "yield_deviation"
        | "supplier_account_changed"
        | "unmapped_article"
        | "price_list_expired"
        | "order_news"
        | "receipt_report"
        | "receipt_differences"
        | "invoice_observed"
        | "price_variation"
        | "payment_due"
        | "account_changed"
        | "ingredient_created"
        | "menu_alert"
        | "menu_invoice_drift"
        | "menu_weekly_report"
        | "sales_sync_failed"
        | "sales_stale"
        | "sales_unknown_channel"
        | "menu_published"
        | "sales_mapping_missing"
        | "menu_cover_margin_low"
        | "menu_monthly_report"
        | "approval_commented"
        | "system_task_critical"
        | "kitchen_alert";
      scope_type: "group" | "brand" | "restaurant";
      version_status: "draft" | "in_review" | "approved" | "published" | "archived";
    };
    CompositeTypes: {
      [_ in never]: never;
    };
  };
  costing: {
    Tables: {
      cost_recalc_queue: {
        Row: {
          attempts: number;
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          entry_number: number;
          error: string | null;
          group_id: string;
          id: string;
          price_record_id: string | null;
          processed_at: string | null;
          reason: Database["costing"]["Enums"]["cost_snapshot_reason"];
          recipe_ids: string[];
          restaurant_ids: string[] | null;
          source_recipe_id: string | null;
          updated_at: string;
          updated_by: string | null;
        };
        ComputedFields: never;
        Insert: {
          attempts?: number;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          entry_number?: never;
          error?: string | null;
          group_id: string;
          id?: string;
          price_record_id?: string | null;
          processed_at?: string | null;
          reason: Database["costing"]["Enums"]["cost_snapshot_reason"];
          recipe_ids: string[];
          restaurant_ids?: string[] | null;
          source_recipe_id?: string | null;
          updated_at?: string;
          updated_by?: string | null;
        };
        Update: {
          attempts?: number;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          entry_number?: never;
          error?: string | null;
          group_id?: string;
          id?: string;
          price_record_id?: string | null;
          processed_at?: string | null;
          reason?: Database["costing"]["Enums"]["cost_snapshot_reason"];
          recipe_ids?: string[];
          restaurant_ids?: string[] | null;
          source_recipe_id?: string | null;
          updated_at?: string;
          updated_by?: string | null;
        };
        Relationships: [
          {
            foreignKeyName: "cost_recalc_queue_price_record_id_fkey";
            columns: ["price_record_id"];
            isOneToOne: false;
            referencedRelation: "price_records";
            referencedColumns: ["id"];
          },
        ];
      };
      cost_scenario_overrides: {
        Row: {
          cleaning_yield: number | null;
          cooking_factor: number | null;
          created_at: string;
          created_by: string | null;
          currency: string;
          deleted_at: string | null;
          deleted_by: string | null;
          group_id: string;
          id: string;
          ingredient_id: string | null;
          kind: Database["costing"]["Enums"]["scenario_override_kind"];
          quantity: number | null;
          recipe_component_id: string | null;
          restaurant_id: string;
          scenario_id: string;
          supplier_id: string | null;
          unit_cost: number | null;
          updated_at: string;
          updated_by: string | null;
        };
        ComputedFields: never;
        Insert: {
          cleaning_yield?: number | null;
          cooking_factor?: number | null;
          created_at?: string;
          created_by?: string | null;
          currency?: string;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id: string;
          id?: string;
          ingredient_id?: string | null;
          kind: Database["costing"]["Enums"]["scenario_override_kind"];
          quantity?: number | null;
          recipe_component_id?: string | null;
          restaurant_id: string;
          scenario_id: string;
          supplier_id?: string | null;
          unit_cost?: number | null;
          updated_at?: string;
          updated_by?: string | null;
        };
        Update: {
          cleaning_yield?: number | null;
          cooking_factor?: number | null;
          created_at?: string;
          created_by?: string | null;
          currency?: string;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id?: string;
          id?: string;
          ingredient_id?: string | null;
          kind?: Database["costing"]["Enums"]["scenario_override_kind"];
          quantity?: number | null;
          recipe_component_id?: string | null;
          restaurant_id?: string;
          scenario_id?: string;
          supplier_id?: string | null;
          unit_cost?: number | null;
          updated_at?: string;
          updated_by?: string | null;
        };
        Relationships: [
          {
            foreignKeyName: "cost_scenario_overrides_scenario_fkey";
            columns: ["scenario_id", "restaurant_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "cost_scenarios";
            referencedColumns: ["id", "restaurant_id", "group_id"];
          },
        ];
      };
      cost_scenarios: {
        Row: {
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          group_id: string;
          id: string;
          name: string;
          restaurant_id: string;
          status: Database["costing"]["Enums"]["scenario_status"];
          updated_at: string;
          updated_by: string | null;
        };
        ComputedFields: never;
        Insert: {
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id: string;
          id?: string;
          name: string;
          restaurant_id: string;
          status?: Database["costing"]["Enums"]["scenario_status"];
          updated_at?: string;
          updated_by?: string | null;
        };
        Update: {
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id?: string;
          id?: string;
          name?: string;
          restaurant_id?: string;
          status?: Database["costing"]["Enums"]["scenario_status"];
          updated_at?: string;
          updated_by?: string | null;
        };
        Relationships: [];
      };
      price_records: {
        Row: {
          approval_request_id: string | null;
          approved_at: string | null;
          approved_by: string | null;
          base_quantity: number;
          brand_id: string | null;
          created_at: string;
          created_by: string | null;
          currency: string;
          deleted_at: string | null;
          deleted_by: string | null;
          discount_amount: number;
          document_type: Database["costing"]["Enums"]["price_document"];
          entry_number: number;
          gross_package_price: number;
          group_id: string;
          id: string;
          invoice_line_id: string | null;
          net_package_price: number;
          notes: string | null;
          package_price: number;
          price_includes_vat: boolean;
          purchase_product_id: string;
          restaurant_id: string | null;
          scope_type: Database["core"]["Enums"]["scope_type"];
          source: Database["costing"]["Enums"]["price_source"];
          supplier_id: string | null;
          updated_at: string;
          updated_by: string | null;
          valid_from: string;
          vat_rate: number | null;
        };
        ComputedFields: never;
        Insert: {
          approval_request_id?: string | null;
          approved_at?: string | null;
          approved_by?: string | null;
          base_quantity: number;
          brand_id?: string | null;
          created_at?: string;
          created_by?: string | null;
          currency?: string;
          deleted_at?: string | null;
          deleted_by?: string | null;
          discount_amount?: number;
          document_type: Database["costing"]["Enums"]["price_document"];
          entry_number?: never;
          gross_package_price: number;
          group_id: string;
          id?: string;
          invoice_line_id?: string | null;
          net_package_price: number;
          notes?: string | null;
          package_price: number;
          price_includes_vat?: boolean;
          purchase_product_id: string;
          restaurant_id?: string | null;
          scope_type: Database["core"]["Enums"]["scope_type"];
          source: Database["costing"]["Enums"]["price_source"];
          supplier_id?: string | null;
          updated_at?: string;
          updated_by?: string | null;
          valid_from: string;
          vat_rate?: number | null;
        };
        Update: {
          approval_request_id?: string | null;
          approved_at?: string | null;
          approved_by?: string | null;
          base_quantity?: number;
          brand_id?: string | null;
          created_at?: string;
          created_by?: string | null;
          currency?: string;
          deleted_at?: string | null;
          deleted_by?: string | null;
          discount_amount?: number;
          document_type?: Database["costing"]["Enums"]["price_document"];
          entry_number?: never;
          gross_package_price?: number;
          group_id?: string;
          id?: string;
          invoice_line_id?: string | null;
          net_package_price?: number;
          notes?: string | null;
          package_price?: number;
          price_includes_vat?: boolean;
          purchase_product_id?: string;
          restaurant_id?: string | null;
          scope_type?: Database["core"]["Enums"]["scope_type"];
          source?: Database["costing"]["Enums"]["price_source"];
          supplier_id?: string | null;
          updated_at?: string;
          updated_by?: string | null;
          valid_from?: string;
          vat_rate?: number | null;
        };
        Relationships: [];
      };
      price_settings: {
        Row: {
          approval_variation_pct: number;
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          group_id: string;
          id: string;
          invoice_weight_tolerance_pct: number;
          lookback_days: number;
          stale_days: number;
          updated_at: string;
          updated_by: string | null;
          yield_alert_pct: number;
        };
        ComputedFields: never;
        Insert: {
          approval_variation_pct?: number;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id: string;
          id?: string;
          invoice_weight_tolerance_pct?: number;
          lookback_days?: number;
          stale_days?: number;
          updated_at?: string;
          updated_by?: string | null;
          yield_alert_pct?: number;
        };
        Update: {
          approval_variation_pct?: number;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id?: string;
          id?: string;
          invoice_weight_tolerance_pct?: number;
          lookback_days?: number;
          stale_days?: number;
          updated_at?: string;
          updated_by?: string | null;
          yield_alert_pct?: number;
        };
        Relationships: [];
      };
      recipe_cost_current: {
        Row: {
          as_of: string;
          cost_per_base_unit: number | null;
          cost_per_portion: number | null;
          created_at: string;
          created_by: string | null;
          currency: string;
          deleted_at: string | null;
          deleted_by: string | null;
          group_id: string;
          id: string;
          method_version: number;
          recipe_id: string;
          recipe_version_id: string;
          reliability: Database["costing"]["Enums"]["cost_reliability"];
          restaurant_id: string;
          total_cost: number | null;
          total_gross_cost: number | null;
          updated_at: string;
          updated_by: string | null;
        };
        ComputedFields: never;
        Insert: {
          as_of: string;
          cost_per_base_unit?: number | null;
          cost_per_portion?: number | null;
          created_at?: string;
          created_by?: string | null;
          currency?: string;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id: string;
          id?: string;
          method_version?: number;
          recipe_id: string;
          recipe_version_id: string;
          reliability: Database["costing"]["Enums"]["cost_reliability"];
          restaurant_id: string;
          total_cost?: number | null;
          total_gross_cost?: number | null;
          updated_at?: string;
          updated_by?: string | null;
        };
        Update: {
          as_of?: string;
          cost_per_base_unit?: number | null;
          cost_per_portion?: number | null;
          created_at?: string;
          created_by?: string | null;
          currency?: string;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id?: string;
          id?: string;
          method_version?: number;
          recipe_id?: string;
          recipe_version_id?: string;
          reliability?: Database["costing"]["Enums"]["cost_reliability"];
          restaurant_id?: string;
          total_cost?: number | null;
          total_gross_cost?: number | null;
          updated_at?: string;
          updated_by?: string | null;
        };
        Relationships: [];
      };
      recipe_cost_snapshot_lines: {
        Row: {
          base_quantity: number | null;
          cleaning_yield: number | null;
          cooking_factor: number | null;
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          gross_unit_cost: number | null;
          group_id: string;
          id: string;
          ingredient_id: string | null;
          item: string;
          line_cost: number | null;
          line_gross_cost: number | null;
          line_order: number;
          line_status: string;
          package_base_quantity: number | null;
          price_level: Database["core"]["Enums"]["scope_type"] | null;
          price_record_id: string | null;
          purchase_quantity: number | null;
          quantity: number;
          quantity_basis: Database["recipes"]["Enums"]["quantity_basis"];
          recipe_version_id: string;
          restaurant_id: string;
          share_pct: number | null;
          snapshot_id: string;
          sub_recipe_id: string | null;
          sub_recipe_version_id: string | null;
          unit_cost: number | null;
          unit_id: string;
          updated_at: string;
          updated_by: string | null;
          vat_condition: Database["org"]["Enums"]["vat_condition"] | null;
          yield_profile_id: string | null;
        };
        ComputedFields: never;
        Insert: {
          base_quantity?: number | null;
          cleaning_yield?: number | null;
          cooking_factor?: number | null;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          gross_unit_cost?: number | null;
          group_id: string;
          id?: string;
          ingredient_id?: string | null;
          item: string;
          line_cost?: number | null;
          line_gross_cost?: number | null;
          line_order: number;
          line_status: string;
          package_base_quantity?: number | null;
          price_level?: Database["core"]["Enums"]["scope_type"] | null;
          price_record_id?: string | null;
          purchase_quantity?: number | null;
          quantity: number;
          quantity_basis: Database["recipes"]["Enums"]["quantity_basis"];
          recipe_version_id: string;
          restaurant_id: string;
          share_pct?: number | null;
          snapshot_id: string;
          sub_recipe_id?: string | null;
          sub_recipe_version_id?: string | null;
          unit_cost?: number | null;
          unit_id: string;
          updated_at?: string;
          updated_by?: string | null;
          vat_condition?: Database["org"]["Enums"]["vat_condition"] | null;
          yield_profile_id?: string | null;
        };
        Update: {
          base_quantity?: number | null;
          cleaning_yield?: number | null;
          cooking_factor?: number | null;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          gross_unit_cost?: number | null;
          group_id?: string;
          id?: string;
          ingredient_id?: string | null;
          item?: string;
          line_cost?: number | null;
          line_gross_cost?: number | null;
          line_order?: number;
          line_status?: string;
          package_base_quantity?: number | null;
          price_level?: Database["core"]["Enums"]["scope_type"] | null;
          price_record_id?: string | null;
          purchase_quantity?: number | null;
          quantity?: number;
          quantity_basis?: Database["recipes"]["Enums"]["quantity_basis"];
          recipe_version_id?: string;
          restaurant_id?: string;
          share_pct?: number | null;
          snapshot_id?: string;
          sub_recipe_id?: string | null;
          sub_recipe_version_id?: string | null;
          unit_cost?: number | null;
          unit_id?: string;
          updated_at?: string;
          updated_by?: string | null;
          vat_condition?: Database["org"]["Enums"]["vat_condition"] | null;
          yield_profile_id?: string | null;
        };
        Relationships: [
          {
            foreignKeyName: "recipe_cost_snapshot_lines_price_record_id_fkey";
            columns: ["price_record_id"];
            isOneToOne: false;
            referencedRelation: "price_records";
            referencedColumns: ["id"];
          },
          {
            foreignKeyName: "recipe_cost_snapshot_lines_snapshot_id_fkey";
            columns: ["snapshot_id"];
            isOneToOne: false;
            referencedRelation: "recipe_cost_snapshots";
            referencedColumns: ["id"];
          },
        ];
      };
      recipe_cost_snapshots: {
        Row: {
          as_of: string;
          cost_per_base_unit: number | null;
          cost_per_portion: number | null;
          created_at: string;
          created_by: string | null;
          currency: string;
          deleted_at: string | null;
          deleted_by: string | null;
          entry_number: number;
          group_id: string;
          id: string;
          method_version: number;
          reason: Database["costing"]["Enums"]["cost_snapshot_reason"];
          recipe_id: string;
          recipe_version_id: string;
          reliability: Database["costing"]["Enums"]["cost_reliability"];
          restaurant_id: string;
          total_cost: number | null;
          total_gross_cost: number | null;
          updated_at: string;
          updated_by: string | null;
        };
        ComputedFields: never;
        Insert: {
          as_of: string;
          cost_per_base_unit?: number | null;
          cost_per_portion?: number | null;
          created_at?: string;
          created_by?: string | null;
          currency?: string;
          deleted_at?: string | null;
          deleted_by?: string | null;
          entry_number?: never;
          group_id: string;
          id?: string;
          method_version?: number;
          reason: Database["costing"]["Enums"]["cost_snapshot_reason"];
          recipe_id: string;
          recipe_version_id: string;
          reliability: Database["costing"]["Enums"]["cost_reliability"];
          restaurant_id: string;
          total_cost?: number | null;
          total_gross_cost?: number | null;
          updated_at?: string;
          updated_by?: string | null;
        };
        Update: {
          as_of?: string;
          cost_per_base_unit?: number | null;
          cost_per_portion?: number | null;
          created_at?: string;
          created_by?: string | null;
          currency?: string;
          deleted_at?: string | null;
          deleted_by?: string | null;
          entry_number?: never;
          group_id?: string;
          id?: string;
          method_version?: number;
          reason?: Database["costing"]["Enums"]["cost_snapshot_reason"];
          recipe_id?: string;
          recipe_version_id?: string;
          reliability?: Database["costing"]["Enums"]["cost_reliability"];
          restaurant_id?: string;
          total_cost?: number | null;
          total_gross_cost?: number | null;
          updated_at?: string;
          updated_by?: string | null;
        };
        Relationships: [];
      };
    };
    Views: {
      [_ in never]: never;
    };
    Functions: {
      apply_import_prices: { Args: { p_request_id: string }; Returns: undefined };
      apply_price: { Args: { p_request_id: string }; Returns: undefined };
      apply_price_direction: { Args: { p_request_id: string }; Returns: undefined };
      approval_price_impact: {
        Args: { p_request_id: string };
        Returns: {
          cost_after: number;
          cost_before: number;
          difference: number;
          difference_pct: number;
          recipe: string;
          recipe_id: string;
          restaurant: string;
          restaurant_id: string;
        }[];
      };
      archive_scenario: { Args: { p_reason: string; p_scenario_id: string }; Returns: undefined };
      category_price_summary: {
        Args: { p_category_id: string; p_restaurant_id: string };
        Returns: {
          current: number;
          missing: number;
          stale: number;
          total: number;
        }[];
      };
      check_price_dates: {
        Args: {
          p_brand_id: string;
          p_product_id: string;
          p_restaurant_id: string;
          p_scope: Database["core"]["Enums"]["scope_type"];
          p_valid_from: string;
        };
        Returns: undefined;
      };
      check_price_proposal: {
        Args: {
          p_brand_id: string;
          p_discount_amount: number;
          p_document_type: string;
          p_notes: string;
          p_package_price: number;
          p_product: Omit<
            Database["catalog"]["Tables"]["purchase_products"]["Row"],
            Database["catalog"]["Tables"]["purchase_products"]["ComputedFields"]
          >;
          p_restaurant_id: string;
          p_scope: Database["core"]["Enums"]["scope_type"];
          p_source: string;
          p_supplier_id: string;
          p_valid_from: string;
          p_vat_rate: number;
        };
        Returns: undefined;
      };
      check_reference: {
        Args: {
          p_req: Omit<
            Database["workflow"]["Tables"]["approval_requests"]["Row"],
            Database["workflow"]["Tables"]["approval_requests"]["ComputedFields"]
          >;
        };
        Returns: undefined;
      };
      create_scenario: {
        Args: { p_name: string; p_reason: string; p_restaurant_id: string };
        Returns: string;
      };
      daily_refresh: { Args: { p_day?: string }; Returns: undefined };
      data_quality: {
        Args: { p_restaurant_id: string };
        Returns: {
          done: number;
          hidden: number;
          indicator: string;
          total: number;
        }[];
      };
      data_quality_items: {
        Args: { p_indicator: string; p_limit?: number; p_offset?: number; p_restaurant_id: string };
        Returns: {
          detail: string;
          item: string;
          item_id: string;
          kind: string;
          total_rows: number;
        }[];
      };
      data_quality_places: {
        Args: { p_limit?: number; p_offset?: number };
        Returns: {
          done: number;
          indicator: string;
          restaurant: string;
          restaurant_id: string;
          total: number;
        }[];
      };
      enqueue_price: { Args: { p_price_record_id: string }; Returns: undefined };
      enqueue_recalc: {
        Args: {
          p_price_record_id?: string;
          p_reason: Database["costing"]["Enums"]["cost_snapshot_reason"];
          p_recipe_ids: string[];
          p_restaurant_ids: string[];
          p_source_recipe_id?: string;
        };
        Returns: undefined;
      };
      enqueue_restaurant: {
        Args: {
          p_reason: Database["costing"]["Enums"]["cost_snapshot_reason"];
          p_restaurant_id: string;
        };
        Returns: undefined;
      };
      fit: { Args: { p_limit: number; p_value: number }; Returns: number };
      has_scope_permission: {
        Args: {
          p_brand_id: string;
          p_group_id: string;
          p_permission: string;
          p_restaurant_id: string;
          p_scope: Database["core"]["Enums"]["scope_type"];
        };
        Returns: boolean;
      };
      home_board: {
        Args: { p_restaurant_id: string };
        Returns: {
          amount: number;
          detail: string;
          item: string;
          item_id: string;
          kind: string;
          section: string;
        }[];
      };
      ingredient_line_cost: {
        Args: {
          p_as_of?: string;
          p_basis?: string;
          p_ingredient_id: string;
          p_process_id?: string;
          p_quantity: number;
          p_restaurant_id: string;
          p_unit_id: string;
        };
        Returns: {
          base_quantity: number;
          inherited: boolean;
          line_cost: number;
          price_level: string;
          price_record_id: string;
          purchase_quantity: number;
          status: string;
          unit_cost: number;
        }[];
      };
      ingredient_line_cost_internal: {
        Args: {
          p_as_of: string;
          p_basis: string;
          p_ingredient_id: string;
          p_process_id: string;
          p_quantity: number;
          p_restaurant_id: string;
          p_unit_id: string;
        };
        Returns: {
          base_quantity: number;
          inherited: boolean;
          line_cost: number;
          price_level: string;
          price_record_id: string;
          purchase_quantity: number;
          stale: boolean;
          status: string;
          unit_cost: number;
          valid_from: string;
        }[];
      };
      ingredient_net_cost: {
        Args: {
          p_ingredient_id: string;
          p_process_id?: string;
          p_quantity: number;
          p_restaurant_id: string;
          p_unit_id: string;
        };
        Returns: {
          gross: number;
          gross_status: string;
          inherited: boolean;
          net: number;
          net_status: string;
          stale: boolean;
          valid_from: string;
        }[];
      };
      ingredient_product_prices: {
        Args: { p_ingredient_id: string; p_restaurant_id: string };
        Returns: {
          base_unit: string;
          days_old: number;
          inherited: boolean;
          is_active: boolean;
          package_cost: number;
          price_level: string;
          price_record_id: string;
          purchase_product_id: string;
          stale: boolean;
          stale_days: number;
          status: string;
          unit_cost: number;
          valid_from: string;
        }[];
      };
      insert_approved_price: {
        Args: {
          p_req: Omit<
            Database["workflow"]["Tables"]["approval_requests"]["Row"],
            Database["workflow"]["Tables"]["approval_requests"]["ComputedFields"]
          >;
        };
        Returns: undefined;
      };
      log_report: {
        Args: {
          p_format: string;
          p_from?: string;
          p_recipe_id?: string;
          p_report: string;
          p_restaurant_id: string;
          p_rows?: number;
          p_to?: string;
        };
        Returns: undefined;
      };
      month_end_snapshots: { Args: Record<PropertyKey, never>; Returns: undefined };
      notify_cost_changed: { Args: { p_recipe_id: string }; Returns: undefined };
      package_amounts: {
        Args: {
          p_discount: number;
          p_document: Database["costing"]["Enums"]["price_document"];
          p_includes_vat: boolean;
          p_price: number;
          p_vat_rate: number;
        };
        Returns: {
          gross_amount: number;
          net_amount: number;
        }[];
      };
      preview_price: {
        Args: {
          p_brand_id: string;
          p_discount_amount: number;
          p_document_type: string;
          p_package_price: number;
          p_price_includes_vat: boolean;
          p_purchase_product_id: string;
          p_restaurant_id: string;
          p_scope_type: string;
          p_source: string;
          p_supplier_id: string;
          p_valid_from: string;
          p_vat_rate: number;
        };
        Returns: Json;
      };
      preview_price_impact: {
        Args: {
          p_brand_id: string;
          p_document_type: string;
          p_gross_unit_cost: number;
          p_net_unit_cost: number;
          p_purchase_product_id: string;
          p_restaurant_id: string;
          p_scope_type: string;
          p_valid_from: string;
        };
        Returns: Json;
      };
      preview_sheet_lines: {
        Args: { p_lines: Json; p_restaurant_id: string; p_version_id: string };
        Returns: {
          cost_unit: string;
          grams: number;
          line_cost: number;
          line_order: number;
          status: string;
          unit_cost: number;
          weight_status: string;
        }[];
      };
      price_impact: {
        Args: { p_limit?: number; p_offset?: number; p_price_record_id: string };
        Returns: {
          calculated_at: string;
          cost_after: number;
          cost_before: number;
          difference: number;
          difference_pct: number;
          ingredient: string;
          recipe: string;
          recipe_id: string;
          restaurant: string;
          restaurant_id: string;
          total_rows: number;
          valid_from: string;
          version_changed: boolean;
        }[];
      };
      price_impact_preview_internal: {
        Args: {
          p_brand_id: string;
          p_document: Database["costing"]["Enums"]["price_document"];
          p_gross_unit: number;
          p_ingredient_id: string;
          p_net_unit: number;
          p_only_costs: boolean;
          p_restaurant_id: string;
          p_scope: Database["core"]["Enums"]["scope_type"];
          p_valid_from: string;
        };
        Returns: {
          can_see: boolean;
          cost_after: number;
          cost_before: number;
          difference: number;
          difference_pct: number;
          recipe: string;
          recipe_id: string;
          restaurant: string;
          restaurant_id: string;
        }[];
      };
      price_origins: {
        Args: { p_price_record_ids: string[] };
        Returns: {
          can_open: boolean;
          invoice_id: string;
          label: string;
          price_record_id: string;
          supplier_name: string;
        }[];
      };
      price_proposal_amounts: {
        Args: {
          p_brand_id: string;
          p_discount_amount: number;
          p_document: Database["costing"]["Enums"]["price_document"];
          p_package_price: number;
          p_price_includes_vat: boolean;
          p_product: Omit<
            Database["catalog"]["Tables"]["purchase_products"]["Row"],
            Database["catalog"]["Tables"]["purchase_products"]["ComputedFields"]
          >;
          p_restaurant_id: string;
          p_scope: Database["core"]["Enums"]["scope_type"];
          p_valid_from: string;
          p_vat_rate: number;
        };
        Returns: {
          base_quantity: number;
          gross_package_price: number;
          gross_unit_cost: number;
          lookback_days: number;
          lookback_id: string;
          net_package_price: number;
          net_unit_cost: number;
          reference_as_of: string;
          reference_gross: number;
          reference_id: string;
          reference_net: number;
          variation: number;
          variation_lookback: number;
          variation_today: number;
        }[];
      };
      price_rows: {
        Args: { p_as_of: string; p_ingredient_id: string; p_restaurant_id: string };
        Returns: {
          base_unit: string;
          document_type: string;
          gross_unit_cost: number;
          ingredient_id: string;
          inherited: boolean;
          net_unit_cost: number;
          price_level: string;
          price_record_id: string;
          product_description: string;
          purchase_product_id: string;
          stale: boolean;
          status: string;
          unit_cost: number;
          valid_from: string;
        }[];
      };
      price_view_brand_ids: { Args: Record<PropertyKey, never>; Returns: string[] };
      price_view_group_ids: { Args: Record<PropertyKey, never>; Returns: string[] };
      process_recalc_queue: { Args: { p_limit?: number }; Returns: number };
      propose_price: {
        Args: {
          p_brand_id: string;
          p_discount_amount: number;
          p_document_type: string;
          p_notes: string;
          p_package_price: number;
          p_price_includes_vat: boolean;
          p_purchase_product_id: string;
          p_reason: string;
          p_restaurant_id: string;
          p_scope_type: string;
          p_source: string;
          p_supplier_id: string;
          p_valid_from: string;
          p_vat_rate: number;
        };
        Returns: string;
      };
      purchase_quantity: {
        Args: { p_base: number; p_basis: string; p_cleaning: number; p_cooking: number };
        Returns: number;
      };
      quality_allowed: { Args: { p_restaurant_id: string }; Returns: boolean };
      quality_indicators: { Args: { p_restaurant_id: string }; Returns: string[] };
      quality_items: {
        Args: { p_restaurant_id: string };
        Returns: {
          detail: string;
          indicator: string;
          item: string;
          item_id: string;
          kind: string;
          ok: boolean;
        }[];
      };
      quality_places: {
        Args: Record<PropertyKey, never>;
        Returns: {
          id: string;
          name: string;
        }[];
      };
      recalc_status: {
        Args: Record<PropertyKey, never>;
        Returns: {
          failed: number;
          pending: number;
        }[];
      };
      recipe_cost: {
        Args: { p_restaurant_id: string; p_version_id: string };
        Returns: {
          cost_per_base_unit: number;
          cost_per_portion: number;
          reliability: Database["costing"]["Enums"]["cost_reliability"];
          total_cost: number;
          total_gross_cost: number;
        }[];
      };
      recipe_cost_lines: {
        Args: { p_restaurant_id: string; p_version_id: string };
        Returns: {
          base_quantity: number;
          ingredient_id: string;
          item: string;
          line_cost: number;
          line_gross_cost: number;
          line_order: number;
          quantity: number;
          quantity_basis: string;
          share_pct: number;
          status: string;
          sub_recipe_id: string;
          unit_id: string;
        }[];
      };
      recipe_line_costs_internal: {
        Args: { p_as_of: string; p_memo?: Json; p_restaurant_id: string; p_version_id: string };
        Returns: Database["costing"]["CompositeTypes"]["recipe_cost_line"][];
        SetofOptions: {
          from: "*";
          to: "recipe_cost_line";
          isOneToOne: false;
          isSetofReturn: true;
        };
      };
      recipe_totals_internal: {
        Args: { p_as_of: string; p_memo?: Json; p_restaurant_id: string; p_version_id: string };
        Returns: Database["costing"]["CompositeTypes"]["recipe_cost_total"];
        SetofOptions: {
          from: "*";
          to: "recipe_cost_total";
          isOneToOne: true;
          isSetofReturn: false;
        };
      };
      recipes_above: { Args: { p_recipe_ids: string[] }; Returns: string[] };
      recipes_below: { Args: { p_recipe_id: string }; Returns: string[] };
      recipes_using_ingredient: { Args: { p_ingredient_id: string }; Returns: string[] };
      reference_price: {
        Args: {
          p_as_of: string;
          p_brand_id: string;
          p_group_id: string;
          p_ingredient_id: string;
          p_restaurant_id: string;
          p_scope: Database["core"]["Enums"]["scope_type"];
        };
        Returns: {
          gross_unit_cost: number;
          net_unit_cost: number;
          price_record_id: string;
          valid_from: string;
        }[];
      };
      refresh_recipes: {
        Args: {
          p_reason: Database["costing"]["Enums"]["cost_snapshot_reason"];
          p_recipe_ids: string[];
          p_restaurant_ids: string[];
        };
        Returns: undefined;
      };
      remove_scenario_override: {
        Args: { p_override_id: string; p_reason: string };
        Returns: undefined;
      };
      report_cost_changes: {
        Args: {
          p_from: string;
          p_limit?: number;
          p_offset?: number;
          p_restaurant_id: string;
          p_to: string;
        };
        Returns: {
          changed_on: string;
          current_cost: number;
          difference: number;
          difference_pct: number;
          in_use: boolean;
          previous: number;
          reason: string;
          recipe: string;
          recipe_id: string;
          recipe_type: string;
          total_rows: number;
          version_number: number;
        }[];
      };
      report_exports: {
        Args: { p_limit?: number };
        Returns: {
          format: string;
          occurred_at: string;
          person: string;
          report: string;
          restaurant: string;
          rows_count: number;
        }[];
      };
      report_ingredients: {
        Args: { p_limit?: number; p_offset?: number; p_restaurant_id: string };
        Returns: {
          category: string;
          item_id: string;
          name: string;
          stale: boolean;
          status: string;
          total_rows: number;
          unit: string;
          unit_cost: number;
          valid_from: string;
        }[];
      };
      report_list: { Args: { p_restaurant_id: string }; Returns: string[] };
      report_places: {
        Args: Record<PropertyKey, never>;
        Returns: {
          id: string;
          name: string;
        }[];
      };
      report_quality: {
        Args: { p_limit?: number; p_offset?: number; p_restaurant_id: string };
        Returns: {
          detail: string;
          indicator: string;
          item: string;
          item_id: string;
          kind: string;
          total_rows: number;
        }[];
      };
      report_recipe_ids: { Args: { p_restaurant_id: string }; Returns: string[] };
      report_recipes: {
        Args: { p_limit?: number; p_offset?: number; p_restaurant_id: string; p_search?: string };
        Returns: {
          code: string;
          name: string;
          recipe_id: string;
          recipe_type: string;
          total_rows: number;
        }[];
      };
      report_usage: {
        Args: { p_limit?: number; p_offset?: number; p_restaurant_id: string };
        Returns: {
          component: string;
          item_id: string;
          kind: string;
          quantity: number;
          recipe: string;
          recipe_id: string;
          through: string;
          total_rows: number;
          unit: string;
          version_number: number;
        }[];
      };
      report_yields: {
        Args: { p_limit?: number; p_offset?: number; p_restaurant_id: string };
        Returns: {
          approved_at: string;
          cleaning_yield: number;
          cooking_factor: number;
          cut: string;
          ingredient: string;
          item_id: string;
          process: string;
          supplier: string;
          total_rows: number;
          waste: number;
        }[];
      };
      require_recipe_cost: {
        Args: { p_restaurant_id: string; p_version_id: string };
        Returns: undefined;
      };
      require_report: { Args: { p_report: string; p_restaurant_id: string }; Returns: undefined };
      require_report_recipe: {
        Args: { p_recipe_id: string; p_report: string; p_restaurant_id: string };
        Returns: undefined;
      };
      require_scenario: {
        Args: { p_active?: boolean; p_scenario_id: string };
        Returns: {
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          group_id: string;
          id: string;
          name: string;
          restaurant_id: string;
          status: Database["costing"]["Enums"]["scenario_status"];
          updated_at: string;
          updated_by: string | null;
        };
        SetofOptions: {
          from: "*";
          to: "cost_scenarios";
          isOneToOne: true;
          isSetofReturn: false;
        };
      };
      resolve_price: {
        Args: { p_as_of?: string; p_ingredient_id: string; p_restaurant_id: string };
        Returns: {
          base_unit: string;
          document_type: string;
          gross_unit_cost: number;
          inherited: boolean;
          net_unit_cost: number;
          price_level: string;
          price_record_id: string;
          product_description: string;
          purchase_product_id: string;
          stale: boolean;
          status: string;
          unit_cost: number;
          valid_from: string;
        }[];
      };
      resolve_price_internal: {
        Args: { p_as_of: string; p_ingredient_id: string; p_restaurant_id: string };
        Returns: {
          base_unit: string;
          document_type: string;
          gross_unit_cost: number;
          inherited: boolean;
          net_unit_cost: number;
          price_level: string;
          price_record_id: string;
          product_description: string;
          purchase_product_id: string;
          stale: boolean;
          status: string;
          unit_cost: number;
          valid_from: string;
        }[];
      };
      resolve_prices: {
        Args: { p_as_of?: string; p_restaurant_id: string };
        Returns: {
          base_unit: string;
          document_type: string;
          gross_unit_cost: number;
          ingredient_id: string;
          inherited: boolean;
          net_unit_cost: number;
          price_level: string;
          price_record_id: string;
          product_description: string;
          purchase_product_id: string;
          stale: boolean;
          status: string;
          unit_cost: number;
          valid_from: string;
        }[];
      };
      restaurant_cost_summary: {
        Args: { p_restaurant_id: string };
        Returns: {
          complete: number;
          incomplete: number;
          stale: number;
          total: number;
          updated_at: string;
        }[];
      };
      restaurant_costs: {
        Args: {
          p_limit?: number;
          p_offset?: number;
          p_order?: string;
          p_recipe_id?: string;
          p_reliability?: Database["costing"]["Enums"]["cost_reliability"];
          p_restaurant_id: string;
          p_search?: string;
        };
        Returns: {
          base_unit: string;
          code: string;
          cost_per_base_unit: number;
          cost_per_portion: number;
          name: string;
          portions: number;
          recipe_id: string;
          recipe_type: string;
          recipe_version_id: string;
          reliability: Database["costing"]["Enums"]["cost_reliability"];
          total_cost: number;
          total_gross_cost: number;
          total_rows: number;
          updated_at: string;
        }[];
      };
      restaurant_recipes: { Args: { p_restaurant_id: string }; Returns: string[] };
      scaled_cost: {
        Args: { p_factor: number; p_restaurant_id: string; p_version_id: string };
        Returns: {
          reliability: Database["costing"]["Enums"]["cost_reliability"];
          total_cost: number;
          total_gross_cost: number;
        }[];
      };
      scenario_changes: {
        Args: { p_scenario_id: string };
        Returns: {
          applies: boolean;
          cleaning_yield: number;
          cooking_factor: number;
          id: string;
          item: string;
          kind: string;
          original_quantity: number;
          quantity: number;
          recipe: string;
          supplier: string;
          unit: string;
          unit_cost: number;
        }[];
      };
      scenario_ingredients: {
        Args: { p_scenario_id: string };
        Returns: {
          id: string;
          name: string;
          unit: string;
          unit_cost: number;
        }[];
      };
      scenario_recipe_lines: {
        Args: { p_recipe_id: string; p_scenario_id: string };
        Returns: {
          id: string;
          item: string;
          line_order: number;
          quantity: number;
          unit: string;
        }[];
      };
      scenario_recipes: {
        Args: { p_scenario_id: string };
        Returns: {
          id: string;
          name: string;
        }[];
      };
      scenario_result: {
        Args: { p_limit?: number; p_offset?: number; p_scenario_id: string };
        Returns: {
          changed_rows: number;
          cost_simulated: number;
          cost_today: number;
          difference: number;
          difference_pct: number;
          portion_simulated: number;
          portion_today: number;
          recipe: string;
          recipe_id: string;
          reliability: Database["costing"]["Enums"]["cost_reliability"];
          top_drop: number;
          top_drop_recipe: string;
          top_rise: number;
          top_rise_recipe: string;
          total_rows: number;
        }[];
      };
      search_text: { Args: { p_text: string }; Returns: string };
      set_scenario_override: {
        Args: {
          p_cleaning_yield?: number;
          p_cooking_factor?: number;
          p_ingredient_id?: string;
          p_kind: string;
          p_quantity?: number;
          p_reason: string;
          p_recipe_component_id?: string;
          p_scenario_id: string;
          p_supplier_id?: string;
          p_unit_cost?: number;
        };
        Returns: undefined;
      };
      store_recipe_cost: {
        Args: {
          p_group_id: string;
          p_lines: Database["costing"]["CompositeTypes"]["recipe_cost_line"][];
          p_reason: Database["costing"]["Enums"]["cost_snapshot_reason"];
          p_recipe_id: string;
          p_restaurant_id: string;
          p_total: Database["costing"]["CompositeTypes"]["recipe_cost_total"];
          p_version_id: string;
        };
        Returns: undefined;
      };
      totals_of_lines: {
        Args: {
          p_lines: Database["costing"]["CompositeTypes"]["recipe_cost_line"][];
          p_version_id: string;
        };
        Returns: Database["costing"]["CompositeTypes"]["recipe_cost_total"];
        SetofOptions: {
          from: "*";
          to: "recipe_cost_total";
          isOneToOne: true;
          isSetofReturn: false;
        };
      };
      update_price_settings: {
        Args: {
          p_approval_variation_pct: number;
          p_group_id: string;
          p_lookback_days?: number;
          p_reason: string;
          p_stale_days: number;
          p_yield_alert_pct?: number;
        };
        Returns: undefined;
      };
      update_yield_alert: {
        Args: { p_group_id: string; p_reason: string; p_yield_alert_pct: number };
        Returns: undefined;
      };
      valid_from_floor: {
        Args: {
          p_brand_id: string;
          p_product_id: string;
          p_restaurant_id: string;
          p_scope: Database["core"]["Enums"]["scope_type"];
        };
        Returns: string;
      };
      visible_recipe_ids: { Args: Record<PropertyKey, never>; Returns: string[] };
    };
    Enums: {
      cost_reliability: "verified" | "estimated" | "stale" | "incomplete";
      cost_snapshot_reason:
        | "publish"
        | "price_change"
        | "yield_change"
        | "assignment"
        | "legal_entity_change"
        | "restaurant_reopened"
        | "daily"
        | "month_end";
      price_document: "invoice" | "no_invoice";
      price_source: "manual" | "test_value" | "excel_import" | "invoice";
      scenario_override_kind: "price" | "yield" | "quantity";
      scenario_status: "active" | "archived";
    };
    CompositeTypes: {
      recipe_cost_line: {
        component_id: string | null;
        line_order: number | null;
        item: string | null;
        ingredient_id: string | null;
        sub_recipe_id: string | null;
        sub_recipe_version_id: string | null;
        quantity: number | null;
        unit_id: string | null;
        quantity_basis: string | null;
        base_quantity: number | null;
        purchase_quantity: number | null;
        yield_profile_id: string | null;
        cleaning_yield: number | null;
        cooking_factor: number | null;
        price_record_id: string | null;
        price_level: string | null;
        package_base_quantity: number | null;
        vat_condition: string | null;
        unit_cost: number | null;
        gross_unit_cost: number | null;
        line_cost: number | null;
        line_gross_cost: number | null;
        estimated: boolean | null;
        stale: boolean | null;
        status: string | null;
      };
      recipe_cost_total: {
        total_cost: number | null;
        total_gross_cost: number | null;
        cost_per_base_unit: number | null;
        cost_per_portion: number | null;
        reliability: Database["costing"]["Enums"]["cost_reliability"] | null;
      };
    };
  };
  imports: {
    Tables: {
      import_errors: {
        Row: {
          code: string;
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          field: string | null;
          group_id: string;
          id: string;
          job_id: string;
          message: string;
          row_id: string | null;
          row_number: number | null;
          severity: Database["imports"]["Enums"]["issue_severity"];
          sheet: string | null;
          updated_at: string;
          updated_by: string | null;
        };
        ComputedFields: never;
        Insert: {
          code: string;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          field?: string | null;
          group_id: string;
          id?: string;
          job_id: string;
          message: string;
          row_id?: string | null;
          row_number?: number | null;
          severity?: Database["imports"]["Enums"]["issue_severity"];
          sheet?: string | null;
          updated_at?: string;
          updated_by?: string | null;
        };
        Update: {
          code?: string;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          field?: string | null;
          group_id?: string;
          id?: string;
          job_id?: string;
          message?: string;
          row_id?: string | null;
          row_number?: number | null;
          severity?: Database["imports"]["Enums"]["issue_severity"];
          sheet?: string | null;
          updated_at?: string;
          updated_by?: string | null;
        };
        Relationships: [
          {
            foreignKeyName: "import_errors_job_fkey";
            columns: ["job_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "import_jobs";
            referencedColumns: ["id", "group_id"];
          },
          {
            foreignKeyName: "import_errors_row_fkey";
            columns: ["row_id", "job_id"];
            isOneToOne: false;
            referencedRelation: "import_staging_rows";
            referencedColumns: ["id", "job_id"];
          },
        ];
      };
      import_jobs: {
        Row: {
          brand_id: string;
          code_prefix: string;
          confirmed_at: string | null;
          confirmed_by: string | null;
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          expected_rows: number | null;
          file_name: string;
          file_sha256: string;
          group_id: string;
          id: string;
          ingredients_confirmed_at: string | null;
          ingredients_confirmed_by: string | null;
          kind: string;
          price_request_id: string | null;
          status: Database["imports"]["Enums"]["job_status"];
          storage_path: string;
          updated_at: string;
          updated_by: string | null;
        };
        ComputedFields: never;
        Insert: {
          brand_id: string;
          code_prefix: string;
          confirmed_at?: string | null;
          confirmed_by?: string | null;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          expected_rows?: number | null;
          file_name: string;
          file_sha256: string;
          group_id: string;
          id?: string;
          ingredients_confirmed_at?: string | null;
          ingredients_confirmed_by?: string | null;
          kind?: string;
          price_request_id?: string | null;
          status?: Database["imports"]["Enums"]["job_status"];
          storage_path: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Update: {
          brand_id?: string;
          code_prefix?: string;
          confirmed_at?: string | null;
          confirmed_by?: string | null;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          expected_rows?: number | null;
          file_name?: string;
          file_sha256?: string;
          group_id?: string;
          id?: string;
          ingredients_confirmed_at?: string | null;
          ingredients_confirmed_by?: string | null;
          kind?: string;
          price_request_id?: string | null;
          status?: Database["imports"]["Enums"]["job_status"];
          storage_path?: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Relationships: [];
      };
      import_prices: {
        Row: {
          created_at: string;
          created_by: string | null;
          currency: string;
          deleted_at: string | null;
          deleted_by: string | null;
          group_id: string;
          id: string;
          job_id: string;
          price: number | null;
          price_per_kg: number | null;
          row_id: string;
          updated_at: string;
          updated_by: string | null;
        };
        ComputedFields: never;
        Insert: {
          created_at?: string;
          created_by?: string | null;
          currency?: string;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id: string;
          id?: string;
          job_id: string;
          price?: number | null;
          price_per_kg?: number | null;
          row_id: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Update: {
          created_at?: string;
          created_by?: string | null;
          currency?: string;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id?: string;
          id?: string;
          job_id?: string;
          price?: number | null;
          price_per_kg?: number | null;
          row_id?: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Relationships: [
          {
            foreignKeyName: "import_prices_job_fkey";
            columns: ["job_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "import_jobs";
            referencedColumns: ["id", "group_id"];
          },
          {
            foreignKeyName: "import_prices_row_fkey";
            columns: ["row_id", "job_id"];
            isOneToOne: false;
            referencedRelation: "import_staging_rows";
            referencedColumns: ["id", "job_id"];
          },
        ];
      };
      import_staging_rows: {
        Row: {
          action: Database["imports"]["Enums"]["row_action"] | null;
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          group_id: string;
          id: string;
          ingredient_id: string | null;
          job_id: string;
          kind: Database["imports"]["Enums"]["row_kind"];
          level: number | null;
          parent_code: string | null;
          parent_row: number | null;
          parsed: NonNullable<Json>;
          purchase_product_id: string | null;
          raw: NonNullable<Json>;
          recipe_id: string | null;
          recipe_version_id: string | null;
          row_number: number;
          sheet: string;
          source_code: string | null;
          updated_at: string;
          updated_by: string | null;
        };
        ComputedFields: never;
        Insert: {
          action?: Database["imports"]["Enums"]["row_action"] | null;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id: string;
          id?: string;
          ingredient_id?: string | null;
          job_id: string;
          kind: Database["imports"]["Enums"]["row_kind"];
          level?: number | null;
          parent_code?: string | null;
          parent_row?: number | null;
          parsed?: NonNullable<Json>;
          purchase_product_id?: string | null;
          raw?: NonNullable<Json>;
          recipe_id?: string | null;
          recipe_version_id?: string | null;
          row_number: number;
          sheet: string;
          source_code?: string | null;
          updated_at?: string;
          updated_by?: string | null;
        };
        Update: {
          action?: Database["imports"]["Enums"]["row_action"] | null;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id?: string;
          id?: string;
          ingredient_id?: string | null;
          job_id?: string;
          kind?: Database["imports"]["Enums"]["row_kind"];
          level?: number | null;
          parent_code?: string | null;
          parent_row?: number | null;
          parsed?: NonNullable<Json>;
          purchase_product_id?: string | null;
          raw?: NonNullable<Json>;
          recipe_id?: string | null;
          recipe_version_id?: string | null;
          row_number?: number;
          sheet?: string;
          source_code?: string | null;
          updated_at?: string;
          updated_by?: string | null;
        };
        Relationships: [
          {
            foreignKeyName: "import_staging_rows_job_fkey";
            columns: ["job_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "import_jobs";
            referencedColumns: ["id", "group_id"];
          },
        ];
      };
    };
    Views: {
      [_ in never]: never;
    };
    Functions: {
      brand_recipes: {
        Args: { p_brand_id: string; p_group_id: string };
        Returns: {
          code: string;
          id: string;
          published_unit: string;
        }[];
      };
      cancel_job: { Args: { p_job_id: string; p_reason: string }; Returns: Json };
      category_name: { Args: { p_parsed: Json }; Returns: string };
      changed_since_validation: { Args: { p_what: string }; Returns: undefined };
      clean: { Args: { p_text: string }; Returns: string };
      confirm_ingredients: { Args: { p_job_id: string; p_reason: string }; Returns: Json };
      confirm_recipes: { Args: { p_job_id: string; p_reason: string }; Returns: Json };
      create_job: {
        Args: {
          p_brand_id: string;
          p_code_prefix: string;
          p_expected_rows?: number;
          p_file_name: string;
          p_file_sha256: string;
          p_reason: string;
          p_storage_path: string;
        };
        Returns: Json;
      };
      file_brand_id: { Args: { p_name: string }; Returns: string };
      file_group_id: { Args: { p_name: string }; Returns: string };
      find_job: {
        Args: { p_job_id: string };
        Returns: {
          brand_id: string;
          code_prefix: string;
          confirmed_at: string | null;
          confirmed_by: string | null;
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          expected_rows: number | null;
          file_name: string;
          file_sha256: string;
          group_id: string;
          id: string;
          ingredients_confirmed_at: string | null;
          ingredients_confirmed_by: string | null;
          kind: string;
          price_request_id: string | null;
          status: Database["imports"]["Enums"]["job_status"];
          storage_path: string;
          updated_at: string;
          updated_by: string | null;
        };
        SetofOptions: {
          from: "*";
          to: "import_jobs";
          isOneToOne: true;
          isSetofReturn: false;
        };
      };
      full_code: { Args: { p_code: string; p_prefix: string }; Returns: string };
      job_summary: {
        Args: { p_job_id: string };
        Returns: {
          action: Database["imports"]["Enums"]["row_action"];
          kind: Database["imports"]["Enums"]["row_kind"];
          rows: number;
        }[];
      };
      lock_job: {
        Args: { p_job_id: string };
        Returns: {
          brand_id: string;
          code_prefix: string;
          confirmed_at: string | null;
          confirmed_by: string | null;
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          expected_rows: number | null;
          file_name: string;
          file_sha256: string;
          group_id: string;
          id: string;
          ingredients_confirmed_at: string | null;
          ingredients_confirmed_by: string | null;
          kind: string;
          price_request_id: string | null;
          status: Database["imports"]["Enums"]["job_status"];
          storage_path: string;
          updated_at: string;
          updated_by: string | null;
        };
        SetofOptions: {
          from: "*";
          to: "import_jobs";
          isOneToOne: true;
          isSetofReturn: false;
        };
      };
      norm: { Args: { p_text: string }; Returns: string };
      num: { Args: { p_value: string }; Returns: number };
      stage_rows: { Args: { p_job_id: string; p_rows: Json }; Returns: Json };
      validate_job: { Args: { p_job_id: string }; Returns: Json };
      validate_job_core: { Args: { p_job_id: string }; Returns: Json };
      visible_job_ids: { Args: Record<PropertyKey, never>; Returns: string[] };
    };
    Enums: {
      issue_severity: "error" | "warning";
      job_status:
        "uploaded" | "staged" | "validated" | "ingredients_confirmed" | "confirmed" | "cancelled";
      row_action: "create" | "reuse" | "skip" | "error";
      row_kind: "ingredient" | "preparation" | "dish" | "line";
    };
    CompositeTypes: {
      [_ in never]: never;
    };
  };
  inventory: {
    Tables: {
      stock_movements: {
        Row: {
          brand_id: string;
          created_at: string;
          created_by: string | null;
          group_id: string;
          id: string;
          ingredient_id: string;
          kind: Database["inventory"]["Enums"]["movement_kind"];
          lot_code: string | null;
          occurred_at: string;
          packages: number | null;
          purchase_product_id: string | null;
          quantity: number;
          restaurant_id: string;
          source_id: string;
          source_table: string;
          unit_id: string;
        };
        ComputedFields: never;
        Insert: {
          brand_id: string;
          created_at?: string;
          created_by?: string | null;
          group_id: string;
          id?: string;
          ingredient_id: string;
          kind: Database["inventory"]["Enums"]["movement_kind"];
          lot_code?: string | null;
          occurred_at: string;
          packages?: number | null;
          purchase_product_id?: string | null;
          quantity: number;
          restaurant_id: string;
          source_id: string;
          source_table: string;
          unit_id: string;
        };
        Update: {
          brand_id?: string;
          created_at?: string;
          created_by?: string | null;
          group_id?: string;
          id?: string;
          ingredient_id?: string;
          kind?: Database["inventory"]["Enums"]["movement_kind"];
          lot_code?: string | null;
          occurred_at?: string;
          packages?: number | null;
          purchase_product_id?: string | null;
          quantity?: number;
          restaurant_id?: string;
          source_id?: string;
          source_table?: string;
          unit_id?: string;
        };
        Relationships: [];
      };
    };
    Views: {
      [_ in never]: never;
    };
    Functions: {
      movement_list: {
        Args: {
          p_from?: string;
          p_ingredient_id?: string;
          p_limit?: number;
          p_lot?: string;
          p_offset?: number;
          p_restaurant_id?: string;
          p_to?: string;
        };
        Returns: {
          id: string;
          ingredient_id: string;
          ingredient_name: string;
          kind: Database["inventory"]["Enums"]["movement_kind"];
          lot_code: string;
          occurred_at: string;
          order_number: string;
          package_name: string;
          packages: number;
          product_name: string;
          purchase_order_id: string;
          quantity: number;
          restaurant_id: string;
          restaurant_name: string;
          supplier_name: string;
          total: number;
          unit_name: string;
        }[];
      };
    };
    Enums: {
      movement_kind: "purchase_receipt" | "sale" | "adjustment" | "count";
    };
    CompositeTypes: {
      [_ in never]: never;
    };
  };
  menu: {
    Tables: {
      alert_deliveries: {
        Row: {
          alert_id: string;
          created_at: string;
          created_by: string | null;
          digest_id: string;
          group_id: string;
          id: string;
          observed_margin_value: number | null;
          user_id: string;
        };
        ComputedFields: never;
        Insert: {
          alert_id: string;
          created_at?: string;
          created_by?: string | null;
          digest_id: string;
          group_id: string;
          id?: string;
          observed_margin_value?: number | null;
          user_id: string;
        };
        Update: {
          alert_id?: string;
          created_at?: string;
          created_by?: string | null;
          digest_id?: string;
          group_id?: string;
          id?: string;
          observed_margin_value?: number | null;
          user_id?: string;
        };
        Relationships: [
          {
            foreignKeyName: "alert_deliveries_alert_fkey";
            columns: ["alert_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "alerts";
            referencedColumns: ["id", "group_id"];
          },
        ];
      };
      alert_events: {
        Row: {
          alert_id: string;
          created_at: string;
          created_by: string | null;
          entry_number: number;
          group_id: string;
          id: string;
          observed_margin_value: number | null;
          reason: string;
          severity: Database["menu"]["Enums"]["alert_severity"];
          status: Database["menu"]["Enums"]["alert_status"];
        };
        ComputedFields: never;
        Insert: {
          alert_id: string;
          created_at?: string;
          created_by?: string | null;
          entry_number?: never;
          group_id: string;
          id?: string;
          observed_margin_value?: number | null;
          reason: string;
          severity: Database["menu"]["Enums"]["alert_severity"];
          status: Database["menu"]["Enums"]["alert_status"];
        };
        Update: {
          alert_id?: string;
          created_at?: string;
          created_by?: string | null;
          entry_number?: never;
          group_id?: string;
          id?: string;
          observed_margin_value?: number | null;
          reason?: string;
          severity?: Database["menu"]["Enums"]["alert_severity"];
          status?: Database["menu"]["Enums"]["alert_status"];
        };
        Relationships: [
          {
            foreignKeyName: "alert_events_alert_fkey";
            columns: ["alert_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "alerts";
            referencedColumns: ["id", "group_id"];
          },
        ];
      };
      alert_queue: {
        Row: {
          attempts: number;
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          entry_number: number;
          error: string | null;
          group_id: string;
          id: string;
          invoice_id: string | null;
          menu_item_ids: string[] | null;
          processed_at: string | null;
          reason: string;
          recipe_ids: string[] | null;
          restaurant_ids: string[] | null;
          updated_at: string;
          updated_by: string | null;
        };
        ComputedFields: never;
        Insert: {
          attempts?: number;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          entry_number?: never;
          error?: string | null;
          group_id: string;
          id?: string;
          invoice_id?: string | null;
          menu_item_ids?: string[] | null;
          processed_at?: string | null;
          reason: string;
          recipe_ids?: string[] | null;
          restaurant_ids?: string[] | null;
          updated_at?: string;
          updated_by?: string | null;
        };
        Update: {
          attempts?: number;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          entry_number?: never;
          error?: string | null;
          group_id?: string;
          id?: string;
          invoice_id?: string | null;
          menu_item_ids?: string[] | null;
          processed_at?: string | null;
          reason?: string;
          recipe_ids?: string[] | null;
          restaurant_ids?: string[] | null;
          updated_at?: string;
          updated_by?: string | null;
        };
        Relationships: [];
      };
      alerts: {
        Row: {
          assignee_id: string | null;
          brand_id: string;
          channel_id: string | null;
          cost_reliability: Database["costing"]["Enums"]["cost_reliability"] | null;
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          group_id: string;
          id: string;
          kind: Database["menu"]["Enums"]["alert_kind"];
          menu_item_id: string;
          monthly_impact_amount: number | null;
          observed_margin_value: number | null;
          opened_at: string;
          per_unit_amount: number | null;
          priority: number;
          resolution: string | null;
          resolved_at: string | null;
          restaurant_id: string;
          severity: Database["menu"]["Enums"]["alert_severity"];
          snoozed_until: string | null;
          status: Database["menu"]["Enums"]["alert_status"];
          status_reason: string | null;
          suggested_action: string | null;
          suggested_list_value: number | null;
          summary: string;
          threshold_margin_value: number | null;
          updated_at: string;
          updated_by: string | null;
          value_unit: string | null;
        };
        ComputedFields: never;
        Insert: {
          assignee_id?: string | null;
          brand_id: string;
          channel_id?: string | null;
          cost_reliability?: Database["costing"]["Enums"]["cost_reliability"] | null;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id: string;
          id?: string;
          kind: Database["menu"]["Enums"]["alert_kind"];
          menu_item_id: string;
          monthly_impact_amount?: number | null;
          observed_margin_value?: number | null;
          opened_at?: string;
          per_unit_amount?: number | null;
          priority?: number;
          resolution?: string | null;
          resolved_at?: string | null;
          restaurant_id: string;
          severity: Database["menu"]["Enums"]["alert_severity"];
          snoozed_until?: string | null;
          status?: Database["menu"]["Enums"]["alert_status"];
          status_reason?: string | null;
          suggested_action?: string | null;
          suggested_list_value?: number | null;
          summary: string;
          threshold_margin_value?: number | null;
          updated_at?: string;
          updated_by?: string | null;
          value_unit?: string | null;
        };
        Update: {
          assignee_id?: string | null;
          brand_id?: string;
          channel_id?: string | null;
          cost_reliability?: Database["costing"]["Enums"]["cost_reliability"] | null;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id?: string;
          id?: string;
          kind?: Database["menu"]["Enums"]["alert_kind"];
          menu_item_id?: string;
          monthly_impact_amount?: number | null;
          observed_margin_value?: number | null;
          opened_at?: string;
          per_unit_amount?: number | null;
          priority?: number;
          resolution?: string | null;
          resolved_at?: string | null;
          restaurant_id?: string;
          severity?: Database["menu"]["Enums"]["alert_severity"];
          snoozed_until?: string | null;
          status?: Database["menu"]["Enums"]["alert_status"];
          status_reason?: string | null;
          suggested_action?: string | null;
          suggested_list_value?: number | null;
          summary?: string;
          threshold_margin_value?: number | null;
          updated_at?: string;
          updated_by?: string | null;
          value_unit?: string | null;
        };
        Relationships: [
          {
            foreignKeyName: "alerts_channel_fkey";
            columns: ["channel_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "sales_channels";
            referencedColumns: ["id", "group_id"];
          },
          {
            foreignKeyName: "alerts_item_fkey";
            columns: ["menu_item_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "menu_items";
            referencedColumns: ["id", "group_id"];
          },
        ];
      };
      channel_terms: {
        Row: {
          channel_fee_rate: number;
          channel_id: string;
          created_at: string;
          created_by: string | null;
          currency: string;
          entry_number: number;
          group_id: string;
          id: string;
          iibb_rate: number;
          in_use: boolean;
          packaging_amount: number;
          payment_fee_rate: number;
          restaurant_id: string;
          valid_from: string;
        };
        ComputedFields: never;
        Insert: {
          channel_fee_rate: number;
          channel_id: string;
          created_at?: string;
          created_by?: string | null;
          currency?: string;
          entry_number?: never;
          group_id: string;
          id?: string;
          iibb_rate: number;
          in_use?: boolean;
          packaging_amount: number;
          payment_fee_rate: number;
          restaurant_id: string;
          valid_from: string;
        };
        Update: {
          channel_fee_rate?: number;
          channel_id?: string;
          created_at?: string;
          created_by?: string | null;
          currency?: string;
          entry_number?: never;
          group_id?: string;
          id?: string;
          iibb_rate?: number;
          in_use?: boolean;
          packaging_amount?: number;
          payment_fee_rate?: number;
          restaurant_id?: string;
          valid_from?: string;
        };
        Relationships: [
          {
            foreignKeyName: "channel_terms_channel_fkey";
            columns: ["channel_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "sales_channels";
            referencedColumns: ["id", "group_id"];
          },
        ];
      };
      engineering_settings: {
        Row: {
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          discount_leak_min_units: number;
          discount_leak_rate: number;
          group_id: string;
          id: string;
          min_availability_rate: number;
          min_category_units: number;
          popularity_drop_periods: number;
          popularity_factor: number;
          updated_at: string;
          updated_by: string | null;
        };
        ComputedFields: never;
        Insert: {
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          discount_leak_min_units?: number;
          discount_leak_rate?: number;
          group_id: string;
          id?: string;
          min_availability_rate?: number;
          min_category_units?: number;
          popularity_drop_periods?: number;
          popularity_factor?: number;
          updated_at?: string;
          updated_by?: string | null;
        };
        Update: {
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          discount_leak_min_units?: number;
          discount_leak_rate?: number;
          group_id?: string;
          id?: string;
          min_availability_rate?: number;
          min_category_units?: number;
          popularity_drop_periods?: number;
          popularity_factor?: number;
          updated_at?: string;
          updated_by?: string | null;
        };
        Relationships: [];
      };
      invoice_drift_notices: {
        Row: {
          created_at: string;
          created_by: string | null;
          detail: NonNullable<Json>;
          group_id: string;
          id: string;
          invoice_id: string;
          item_ids: string[];
          restaurant_id: string;
          title: string;
        };
        ComputedFields: never;
        Insert: {
          created_at?: string;
          created_by?: string | null;
          detail?: NonNullable<Json>;
          group_id: string;
          id?: string;
          invoice_id: string;
          item_ids: string[];
          restaurant_id: string;
          title: string;
        };
        Update: {
          created_at?: string;
          created_by?: string | null;
          detail?: NonNullable<Json>;
          group_id?: string;
          id?: string;
          invoice_id?: string;
          item_ids?: string[];
          restaurant_id?: string;
          title?: string;
        };
        Relationships: [];
      };
      menu_engineering_results: {
        Row: {
          category_id: string | null;
          category_n: number | null;
          category_status: string;
          category_units: number | null;
          channel_id: string;
          charged_amount: number;
          cm_total: number | null;
          cm_unit: number | null;
          cost_total: number | null;
          cost_unit: number | null;
          created_at: string;
          created_by: string | null;
          currency: string;
          days_listed: number;
          exclusive_ingredient: boolean;
          food_cost_rate: number | null;
          group_id: string;
          id: string;
          list_amount: number | null;
          listed_charged_amount: number | null;
          listed_units: number;
          margin_cut: number | null;
          menu_item_id: string;
          month: string;
          net_sales: number | null;
          opportunity_amount: number | null;
          pavesic: string | null;
          popularity_cut: number | null;
          previous_quadrant: string | null;
          quadrant: string | null;
          restaurant_id: string;
          run_id: string;
          share: number | null;
          status: string;
          strategic_dog: boolean;
          units: number;
          variable_total: number | null;
        };
        ComputedFields: never;
        Insert: {
          category_id?: string | null;
          category_n?: number | null;
          category_status: string;
          category_units?: number | null;
          channel_id: string;
          charged_amount: number;
          cm_total?: number | null;
          cm_unit?: number | null;
          cost_total?: number | null;
          cost_unit?: number | null;
          created_at?: string;
          created_by?: string | null;
          currency?: string;
          days_listed: number;
          exclusive_ingredient?: boolean;
          food_cost_rate?: number | null;
          group_id: string;
          id?: string;
          list_amount?: number | null;
          listed_charged_amount?: number | null;
          listed_units?: number;
          margin_cut?: number | null;
          menu_item_id: string;
          month: string;
          net_sales?: number | null;
          opportunity_amount?: number | null;
          pavesic?: string | null;
          popularity_cut?: number | null;
          previous_quadrant?: string | null;
          quadrant?: string | null;
          restaurant_id: string;
          run_id: string;
          share?: number | null;
          status: string;
          strategic_dog?: boolean;
          units: number;
          variable_total?: number | null;
        };
        Update: {
          category_id?: string | null;
          category_n?: number | null;
          category_status?: string;
          category_units?: number | null;
          channel_id?: string;
          charged_amount?: number;
          cm_total?: number | null;
          cm_unit?: number | null;
          cost_total?: number | null;
          cost_unit?: number | null;
          created_at?: string;
          created_by?: string | null;
          currency?: string;
          days_listed?: number;
          exclusive_ingredient?: boolean;
          food_cost_rate?: number | null;
          group_id?: string;
          id?: string;
          list_amount?: number | null;
          listed_charged_amount?: number | null;
          listed_units?: number;
          margin_cut?: number | null;
          menu_item_id?: string;
          month?: string;
          net_sales?: number | null;
          opportunity_amount?: number | null;
          pavesic?: string | null;
          popularity_cut?: number | null;
          previous_quadrant?: string | null;
          quadrant?: string | null;
          restaurant_id?: string;
          run_id?: string;
          share?: number | null;
          status?: string;
          strategic_dog?: boolean;
          units?: number;
          variable_total?: number | null;
        };
        Relationships: [
          {
            foreignKeyName: "menu_engineering_results_channel_fkey";
            columns: ["channel_id"];
            isOneToOne: false;
            referencedRelation: "sales_channels";
            referencedColumns: ["id"];
          },
          {
            foreignKeyName: "menu_engineering_results_item_fkey";
            columns: ["menu_item_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "menu_items";
            referencedColumns: ["id", "group_id"];
          },
          {
            foreignKeyName: "menu_engineering_results_run_fkey";
            columns: ["run_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "menu_engineering_runs";
            referencedColumns: ["id", "group_id"];
          },
        ];
      };
      menu_engineering_runs: {
        Row: {
          cost_source: string;
          created_at: string;
          created_by: string | null;
          digest: string;
          group_id: string;
          id: string;
          is_closed: boolean;
          month: string;
          period_from: string;
          period_to: string;
          restaurant_id: string;
          settings: NonNullable<Json>;
          version: number;
        };
        ComputedFields: never;
        Insert: {
          cost_source: string;
          created_at?: string;
          created_by?: string | null;
          digest: string;
          group_id: string;
          id?: string;
          is_closed: boolean;
          month: string;
          period_from: string;
          period_to: string;
          restaurant_id: string;
          settings: NonNullable<Json>;
          version: number;
        };
        Update: {
          cost_source?: string;
          created_at?: string;
          created_by?: string | null;
          digest?: string;
          group_id?: string;
          id?: string;
          is_closed?: boolean;
          month?: string;
          period_from?: string;
          period_to?: string;
          restaurant_id?: string;
          settings?: NonNullable<Json>;
          version?: number;
        };
        Relationships: [];
      };
      menu_item_components: {
        Row: {
          choice_share: number;
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          group_id: string;
          id: string;
          kind: Database["menu"]["Enums"]["component_kind"];
          menu_item_id: string;
          portion_factor: number;
          recipe_id: string;
          updated_at: string;
          updated_by: string | null;
        };
        ComputedFields: never;
        Insert: {
          choice_share?: number;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id: string;
          id?: string;
          kind?: Database["menu"]["Enums"]["component_kind"];
          menu_item_id: string;
          portion_factor?: number;
          recipe_id: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Update: {
          choice_share?: number;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id?: string;
          id?: string;
          kind?: Database["menu"]["Enums"]["component_kind"];
          menu_item_id?: string;
          portion_factor?: number;
          recipe_id?: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Relationships: [
          {
            foreignKeyName: "menu_item_components_item_fkey";
            columns: ["menu_item_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "menu_items";
            referencedColumns: ["id", "group_id"];
          },
        ];
      };
      menu_item_tags: {
        Row: {
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          group_id: string;
          id: string;
          menu_item_id: string;
          reason: string | null;
          tag: Database["menu"]["Enums"]["menu_tag"];
          updated_at: string;
          updated_by: string | null;
          valid_from: string;
          valid_to: string | null;
        };
        ComputedFields: never;
        Insert: {
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id: string;
          id?: string;
          menu_item_id: string;
          reason?: string | null;
          tag: Database["menu"]["Enums"]["menu_tag"];
          updated_at?: string;
          updated_by?: string | null;
          valid_from: string;
          valid_to?: string | null;
        };
        Update: {
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id?: string;
          id?: string;
          menu_item_id?: string;
          reason?: string | null;
          tag?: Database["menu"]["Enums"]["menu_tag"];
          updated_at?: string;
          updated_by?: string | null;
          valid_from?: string;
          valid_to?: string | null;
        };
        Relationships: [
          {
            foreignKeyName: "menu_item_tags_item_fkey";
            columns: ["menu_item_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "menu_items";
            referencedColumns: ["id", "group_id"];
          },
        ];
      };
      menu_items: {
        Row: {
          brand_id: string;
          code: string;
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          display_name: string;
          group_id: string;
          id: string;
          listed_on: string;
          menu_description: string | null;
          portion_factor: number;
          recipe_id: string;
          status: Database["menu"]["Enums"]["menu_item_status"];
          updated_at: string;
          updated_by: string | null;
        };
        ComputedFields: never;
        Insert: {
          brand_id: string;
          code: string;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          display_name: string;
          group_id: string;
          id?: string;
          listed_on: string;
          menu_description?: string | null;
          portion_factor?: number;
          recipe_id: string;
          status?: Database["menu"]["Enums"]["menu_item_status"];
          updated_at?: string;
          updated_by?: string | null;
        };
        Update: {
          brand_id?: string;
          code?: string;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          display_name?: string;
          group_id?: string;
          id?: string;
          listed_on?: string;
          menu_description?: string | null;
          portion_factor?: number;
          recipe_id?: string;
          status?: Database["menu"]["Enums"]["menu_item_status"];
          updated_at?: string;
          updated_by?: string | null;
        };
        Relationships: [];
      };
      menu_version_items: {
        Row: {
          allergens: Json | null;
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          description_override: string | null;
          display_name: string | null;
          gluten_free: boolean | null;
          group_id: string;
          id: string;
          list_value: number | null;
          menu_description: string | null;
          menu_item_id: string;
          menu_version_id: string;
          sale_price_id: string | null;
          section: string;
          sort_order: number;
          updated_at: string;
          updated_by: string | null;
          vat_rate: number | null;
        };
        ComputedFields: never;
        Insert: {
          allergens?: Json | null;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          description_override?: string | null;
          display_name?: string | null;
          gluten_free?: boolean | null;
          group_id: string;
          id?: string;
          list_value?: number | null;
          menu_description?: string | null;
          menu_item_id: string;
          menu_version_id: string;
          sale_price_id?: string | null;
          section: string;
          sort_order?: number;
          updated_at?: string;
          updated_by?: string | null;
          vat_rate?: number | null;
        };
        Update: {
          allergens?: Json | null;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          description_override?: string | null;
          display_name?: string | null;
          gluten_free?: boolean | null;
          group_id?: string;
          id?: string;
          list_value?: number | null;
          menu_description?: string | null;
          menu_item_id?: string;
          menu_version_id?: string;
          sale_price_id?: string | null;
          section?: string;
          sort_order?: number;
          updated_at?: string;
          updated_by?: string | null;
          vat_rate?: number | null;
        };
        Relationships: [
          {
            foreignKeyName: "menu_version_items_item_fkey";
            columns: ["menu_item_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "menu_items";
            referencedColumns: ["id", "group_id"];
          },
          {
            foreignKeyName: "menu_version_items_price_fkey";
            columns: ["sale_price_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "sale_prices";
            referencedColumns: ["id", "group_id"];
          },
          {
            foreignKeyName: "menu_version_items_version_fkey";
            columns: ["menu_version_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "menu_versions";
            referencedColumns: ["id", "group_id"];
          },
        ];
      };
      menu_versions: {
        Row: {
          archived_at: string | null;
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          group_id: string;
          id: string;
          menu_id: string;
          published_at: string | null;
          published_by: string | null;
          reason: string | null;
          request_id: string | null;
          status: Database["core"]["Enums"]["version_status"];
          submitted_at: string | null;
          submitted_by: string | null;
          updated_at: string;
          updated_by: string | null;
          version_number: number;
        };
        ComputedFields: never;
        Insert: {
          archived_at?: string | null;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id: string;
          id?: string;
          menu_id: string;
          published_at?: string | null;
          published_by?: string | null;
          reason?: string | null;
          request_id?: string | null;
          status?: Database["core"]["Enums"]["version_status"];
          submitted_at?: string | null;
          submitted_by?: string | null;
          updated_at?: string;
          updated_by?: string | null;
          version_number: number;
        };
        Update: {
          archived_at?: string | null;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id?: string;
          id?: string;
          menu_id?: string;
          published_at?: string | null;
          published_by?: string | null;
          reason?: string | null;
          request_id?: string | null;
          status?: Database["core"]["Enums"]["version_status"];
          submitted_at?: string | null;
          submitted_by?: string | null;
          updated_at?: string;
          updated_by?: string | null;
          version_number?: number;
        };
        Relationships: [
          {
            foreignKeyName: "menu_versions_menu_fkey";
            columns: ["menu_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "menus";
            referencedColumns: ["id", "group_id"];
          },
        ];
      };
      menus: {
        Row: {
          brand_id: string;
          channel_id: string;
          code: string;
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          group_id: string;
          id: string;
          name: string;
          restaurant_id: string | null;
          service_period_id: string;
          updated_at: string;
          updated_by: string | null;
        };
        ComputedFields: never;
        Insert: {
          brand_id: string;
          channel_id: string;
          code: string;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id: string;
          id?: string;
          name: string;
          restaurant_id?: string | null;
          service_period_id: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Update: {
          brand_id?: string;
          channel_id?: string;
          code?: string;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id?: string;
          id?: string;
          name?: string;
          restaurant_id?: string | null;
          service_period_id?: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Relationships: [
          {
            foreignKeyName: "menus_channel_fkey";
            columns: ["channel_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "sales_channels";
            referencedColumns: ["id", "group_id"];
          },
          {
            foreignKeyName: "menus_period_fkey";
            columns: ["service_period_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "service_periods";
            referencedColumns: ["id", "group_id"];
          },
        ];
      };
      monthly_report_deliveries: {
        Row: {
          created_at: string;
          created_by: string | null;
          group_id: string;
          id: string;
          month: string;
          user_id: string;
        };
        ComputedFields: never;
        Insert: {
          created_at?: string;
          created_by?: string | null;
          group_id: string;
          id?: string;
          month: string;
          user_id: string;
        };
        Update: {
          created_at?: string;
          created_by?: string | null;
          group_id?: string;
          id?: string;
          month?: string;
          user_id?: string;
        };
        Relationships: [];
      };
      pricing_policies: {
        Row: {
          brand_id: string | null;
          category_id: string | null;
          channel_id: string | null;
          created_at: string;
          created_by: string | null;
          currency: string;
          deleted_at: string | null;
          deleted_by: string | null;
          grace_days: number | null;
          group_id: string;
          id: string;
          level: Database["menu"]["Enums"]["policy_level"];
          max_channel_spread_rate: number | null;
          max_drift_rate: number | null;
          max_food_cost_rate: number | null;
          max_list_value: number | null;
          menu_item_id: string | null;
          min_list_value: number | null;
          min_margin_amount: number | null;
          restaurant_id: string | null;
          rounding: string | null;
          target_food_cost_rate: number | null;
          updated_at: string;
          updated_by: string | null;
          warn_channel_spread_rate: number | null;
          warn_drift_rate: number | null;
          warn_food_cost_rate: number | null;
          warn_margin_amount: number | null;
        };
        ComputedFields: never;
        Insert: {
          brand_id?: string | null;
          category_id?: string | null;
          channel_id?: string | null;
          created_at?: string;
          created_by?: string | null;
          currency?: string;
          deleted_at?: string | null;
          deleted_by?: string | null;
          grace_days?: number | null;
          group_id: string;
          id?: string;
          level: Database["menu"]["Enums"]["policy_level"];
          max_channel_spread_rate?: number | null;
          max_drift_rate?: number | null;
          max_food_cost_rate?: number | null;
          max_list_value?: number | null;
          menu_item_id?: string | null;
          min_list_value?: number | null;
          min_margin_amount?: number | null;
          restaurant_id?: string | null;
          rounding?: string | null;
          target_food_cost_rate?: number | null;
          updated_at?: string;
          updated_by?: string | null;
          warn_channel_spread_rate?: number | null;
          warn_drift_rate?: number | null;
          warn_food_cost_rate?: number | null;
          warn_margin_amount?: number | null;
        };
        Update: {
          brand_id?: string | null;
          category_id?: string | null;
          channel_id?: string | null;
          created_at?: string;
          created_by?: string | null;
          currency?: string;
          deleted_at?: string | null;
          deleted_by?: string | null;
          grace_days?: number | null;
          group_id?: string;
          id?: string;
          level?: Database["menu"]["Enums"]["policy_level"];
          max_channel_spread_rate?: number | null;
          max_drift_rate?: number | null;
          max_food_cost_rate?: number | null;
          max_list_value?: number | null;
          menu_item_id?: string | null;
          min_list_value?: number | null;
          min_margin_amount?: number | null;
          restaurant_id?: string | null;
          rounding?: string | null;
          target_food_cost_rate?: number | null;
          updated_at?: string;
          updated_by?: string | null;
          warn_channel_spread_rate?: number | null;
          warn_drift_rate?: number | null;
          warn_food_cost_rate?: number | null;
          warn_margin_amount?: number | null;
        };
        Relationships: [
          {
            foreignKeyName: "pricing_policies_channel_fkey";
            columns: ["channel_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "sales_channels";
            referencedColumns: ["id", "group_id"];
          },
          {
            foreignKeyName: "pricing_policies_item_fkey";
            columns: ["menu_item_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "menu_items";
            referencedColumns: ["id", "group_id"];
          },
        ];
      };
      sale_price_costs: {
        Row: {
          cost_at_set_amount: number | null;
          cost_snapshot_id: string | null;
          created_at: string;
          created_by: string | null;
          currency: string;
          group_id: string;
          id: string;
          reliability: Database["costing"]["Enums"]["cost_reliability"] | null;
          restaurant_id: string;
          sale_price_id: string;
        };
        ComputedFields: never;
        Insert: {
          cost_at_set_amount?: number | null;
          cost_snapshot_id?: string | null;
          created_at?: string;
          created_by?: string | null;
          currency?: string;
          group_id: string;
          id?: string;
          reliability?: Database["costing"]["Enums"]["cost_reliability"] | null;
          restaurant_id: string;
          sale_price_id: string;
        };
        Update: {
          cost_at_set_amount?: number | null;
          cost_snapshot_id?: string | null;
          created_at?: string;
          created_by?: string | null;
          currency?: string;
          group_id?: string;
          id?: string;
          reliability?: Database["costing"]["Enums"]["cost_reliability"] | null;
          restaurant_id?: string;
          sale_price_id?: string;
        };
        Relationships: [
          {
            foreignKeyName: "sale_price_costs_price_fkey";
            columns: ["sale_price_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "sale_prices";
            referencedColumns: ["id", "group_id"];
          },
        ];
      };
      sale_prices: {
        Row: {
          batch_id: string | null;
          brand_id: string;
          channel_id: string;
          created_at: string;
          created_by: string | null;
          currency: string;
          entry_number: number;
          follows_brand: boolean;
          group_id: string;
          id: string;
          list_value: number | null;
          menu_item_id: string;
          request_id: string | null;
          restaurant_id: string | null;
          valid_from: string;
          vat_rate: number;
        };
        ComputedFields: never;
        Insert: {
          batch_id?: string | null;
          brand_id: string;
          channel_id: string;
          created_at?: string;
          created_by?: string | null;
          currency?: string;
          entry_number?: never;
          follows_brand?: boolean;
          group_id: string;
          id?: string;
          list_value?: number | null;
          menu_item_id: string;
          request_id?: string | null;
          restaurant_id?: string | null;
          valid_from: string;
          vat_rate: number;
        };
        Update: {
          batch_id?: string | null;
          brand_id?: string;
          channel_id?: string;
          created_at?: string;
          created_by?: string | null;
          currency?: string;
          entry_number?: never;
          follows_brand?: boolean;
          group_id?: string;
          id?: string;
          list_value?: number | null;
          menu_item_id?: string;
          request_id?: string | null;
          restaurant_id?: string | null;
          valid_from?: string;
          vat_rate?: number;
        };
        Relationships: [
          {
            foreignKeyName: "sale_prices_channel_fkey";
            columns: ["channel_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "sales_channels";
            referencedColumns: ["id", "group_id"];
          },
          {
            foreignKeyName: "sale_prices_item_fkey";
            columns: ["menu_item_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "menu_items";
            referencedColumns: ["id", "group_id"];
          },
        ];
      };
      sales_channels: {
        Row: {
          code: string;
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          group_id: string;
          id: string;
          is_base: boolean;
          name: string;
          sort_order: number;
          updated_at: string;
          updated_by: string | null;
        };
        ComputedFields: never;
        Insert: {
          code: string;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id: string;
          id?: string;
          is_base?: boolean;
          name: string;
          sort_order?: number;
          updated_at?: string;
          updated_by?: string | null;
        };
        Update: {
          code?: string;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id?: string;
          id?: string;
          is_base?: boolean;
          name?: string;
          sort_order?: number;
          updated_at?: string;
          updated_by?: string | null;
        };
        Relationships: [];
      };
      service_periods: {
        Row: {
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          group_id: string;
          id: string;
          is_active: boolean;
          name: string;
          sort_order: number;
          updated_at: string;
          updated_by: string | null;
        };
        ComputedFields: never;
        Insert: {
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id: string;
          id?: string;
          is_active?: boolean;
          name: string;
          sort_order?: number;
          updated_at?: string;
          updated_by?: string | null;
        };
        Update: {
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id?: string;
          id?: string;
          is_active?: boolean;
          name?: string;
          sort_order?: number;
          updated_at?: string;
          updated_by?: string | null;
        };
        Relationships: [];
      };
      weekly_report_deliveries: {
        Row: {
          created_at: string;
          created_by: string | null;
          group_id: string;
          id: string;
          user_id: string;
          week_start: string;
        };
        ComputedFields: never;
        Insert: {
          created_at?: string;
          created_by?: string | null;
          group_id: string;
          id?: string;
          user_id: string;
          week_start: string;
        };
        Update: {
          created_at?: string;
          created_by?: string | null;
          group_id?: string;
          id?: string;
          user_id?: string;
          week_start?: string;
        };
        Relationships: [];
      };
    };
    Views: {
      [_ in never]: never;
    };
    Functions: {
      alert_assignees: {
        Args: { p_restaurant_id: string };
        Returns: {
          name: string;
          user_id: string;
        }[];
      };
      alert_audience: {
        Args: { p_kind: Database["menu"]["Enums"]["alert_kind"] };
        Returns: string[];
      };
      alert_findings: {
        Args: { p_as_of?: string; p_menu_item_id: string; p_restaurant_id: string };
        Returns: {
          channel_id: string;
          kind: Database["menu"]["Enums"]["alert_kind"];
          observed: number;
          per_unit: number;
          reliability: Database["costing"]["Enums"]["cost_reliability"];
          severity: Database["menu"]["Enums"]["alert_severity"];
          suggested_action: string;
          suggested_list_value: number;
          summary: string;
          threshold: number;
          value_unit: string;
        }[];
      };
      alert_kind_label: {
        Args: { p_kind: Database["menu"]["Enums"]["alert_kind"] };
        Returns: string;
      };
      alert_needs_sales: {
        Args: { p_kind: Database["menu"]["Enums"]["alert_kind"] };
        Returns: boolean;
      };
      alert_recipients: { Args: { p_restaurant_id: string; p_roles: string[] }; Returns: string[] };
      alert_value_moved: {
        Args: { p_before: number; p_now: number; p_threshold: number; p_unit: string };
        Returns: boolean;
      };
      alerts_list: {
        Args: { p_include_resolved?: boolean; p_restaurant_id?: string };
        Returns: {
          assignee_id: string;
          assignee_name: string;
          audience: string;
          can_manage: boolean;
          channel_id: string;
          channel_name: string;
          cost_reliability: Database["costing"]["Enums"]["cost_reliability"];
          id: string;
          item_name: string;
          kind: Database["menu"]["Enums"]["alert_kind"];
          kind_label: string;
          menu_item_id: string;
          monthly_impact_amount: number;
          observed_margin_value: number;
          opened_at: string;
          per_unit_amount: number;
          priority: number;
          resolved_at: string;
          restaurant_id: string;
          restaurant_name: string;
          severity: Database["menu"]["Enums"]["alert_severity"];
          snoozed_until: string;
          status: Database["menu"]["Enums"]["alert_status"];
          status_reason: string;
          suggested_action: string;
          suggested_list_value: number;
          summary: string;
          threshold_margin_value: number;
          value_unit: string;
        }[];
      };
      apply_menu_version: { Args: { p_request_id: string }; Returns: undefined };
      apply_price: { Args: { p_request_id: string }; Returns: undefined };
      band_severity: {
        Args: { p_direction: string; p_limit: number; p_value: number; p_warn: number };
        Returns: Database["menu"]["Enums"]["alert_severity"];
      };
      base_channel: { Args: { p_group_id: string }; Returns: string };
      brand_list_price: {
        Args: { p_as_of: string; p_channel_id: string; p_menu_item_id: string };
        Returns: {
          channel_fallback: boolean;
          list_value: number;
          sale_price_id: string;
          vat_rate: number;
        }[];
      };
      can_follow_brand: {
        Args: { p_channel_id: string; p_menu_item_id: string; p_restaurant_id: string };
        Returns: boolean;
      };
      can_see_margins: { Args: { p_restaurant_id: string }; Returns: boolean };
      can_see_matrix: { Args: { p_restaurant_id: string }; Returns: boolean };
      category_counts: {
        Args: { p_restaurant_id: string };
        Returns: {
          category_id: string;
          code: string;
          item_count: number;
          name: string;
        }[];
      };
      check_cover_margin: { Args: Record<PropertyKey, never>; Returns: number };
      compute_all_matrices: { Args: Record<PropertyKey, never>; Returns: number };
      compute_matrix: { Args: { p_month: string; p_restaurant_id: string }; Returns: string };
      create_channel: {
        Args: { p_code: string; p_group_id: string; p_name: string; p_sort_order?: number };
        Returns: Json;
      };
      create_menu: {
        Args: {
          p_brand_id: string;
          p_channel_id: string;
          p_name: string;
          p_reason: string;
          p_restaurant_id: string;
          p_service_period_id: string;
        };
        Returns: Json;
      };
      create_menu_item: {
        Args: {
          p_brand_id: string;
          p_display_name: string;
          p_menu_description?: string;
          p_portion_factor?: number;
          p_recipe_id: string;
        };
        Returns: Json;
      };
      create_menu_item_with_price: {
        Args: {
          p_display_name: string;
          p_list_value: number;
          p_reason: string;
          p_recipe_id: string;
          p_restaurant_id: string;
        };
        Returns: Json;
      };
      critical_alert_count: { Args: { p_restaurant_id: string }; Returns: number };
      decide_price_batch: {
        Args: { p_batch_id: string; p_comment?: string; p_decision: string };
        Returns: Json;
      };
      deliver_alerts: { Args: Record<PropertyKey, never>; Returns: number };
      effective_recipe: { Args: { p_recipe_id: string; p_restaurant_id: string }; Returns: string };
      enqueue_alert_check: {
        Args: {
          p_group_id: string;
          p_invoice_id?: string;
          p_menu_item_ids?: string[];
          p_reason: string;
          p_recipe_ids?: string[];
          p_restaurant_ids?: string[];
        };
        Returns: undefined;
      };
      evaluate_alerts: {
        Args: { p_group_id: string; p_menu_item_ids?: string[]; p_restaurant_ids?: string[] };
        Returns: number;
      };
      evaluate_all_alerts: { Args: Record<PropertyKey, never>; Returns: number };
      home_panel: { Args: { p_restaurant_id: string }; Returns: Json };
      item_channel_margins: {
        Args: { p_menu_item_id: string; p_restaurant_id: string };
        Returns: {
          channel_fallback: boolean;
          channel_id: string;
          channel_name: string;
          food_cost_rate: number;
          gross_margin: number;
          is_base: boolean;
          list_value: number;
          missing: string[];
          net_margin: number;
          net_value: number;
          suggested_list_value: number;
          suggestion_conflict: string;
          variable_costs: number;
        }[];
      };
      item_cost: {
        Args: { p_menu_item_id: string; p_restaurant_id: string };
        Returns: {
          cost_value: number;
          effective_recipe_id: string;
          missing: string;
          reliability: Database["costing"]["Enums"]["cost_reliability"];
          snapshot_id: string;
        }[];
      };
      item_cost_at: {
        Args: { p_as_of: string; p_menu_item_id: string; p_restaurant_id: string };
        Returns: {
          cost_value: number;
          from_snapshot: boolean;
          reliability: Database["costing"]["Enums"]["cost_reliability"];
        }[];
      };
      item_economics: {
        Args: {
          p_as_of: string;
          p_base_channel_id?: string;
          p_channel_id: string;
          p_context_known?: boolean;
          p_menu_item_id: string;
          p_restaurant_id: string;
          p_terms?: Omit<
            Database["menu"]["Tables"]["channel_terms"]["Row"],
            Database["menu"]["Tables"]["channel_terms"]["ComputedFields"]
          >;
          p_vat?: Database["org"]["Enums"]["vat_condition"];
        };
        Returns: {
          channel_fallback: boolean;
          cost_at_set: number;
          cost_value: number;
          drift_rate: number;
          food_cost_rate: number;
          gross_margin: number;
          has_policy: boolean;
          list_value: number;
          markup: number;
          max_drift_rate: number;
          max_food_cost_rate: number;
          min_margin_amount: number;
          missing: string[];
          net_margin: number;
          net_value: number;
          price_level: string;
          price_valid_from: string;
          reliability: Database["costing"]["Enums"]["cost_reliability"];
          sale_price_id: string;
          suggested_by_food_cost: number;
          suggested_by_margin: number;
          suggested_list_value: number;
          suggested_to_recover: number;
          suggestion_conflict: string;
          target_food_cost_rate: number;
          variable_costs: number;
          vat_rate: number;
          warn_drift_rate: number;
          warn_food_cost_rate: number;
          warn_margin_amount: number;
        }[];
      };
      item_fits_menu: { Args: { p_menu_id: string; p_menu_item_id: string }; Returns: boolean };
      item_margins: {
        Args: {
          p_category_id?: string;
          p_channel_id?: string;
          p_restaurant_id: string;
          p_search?: string;
        };
        Returns: {
          category_id: string;
          category_name: string;
          channel_fallback: boolean;
          code: string;
          cost_value: number;
          display_name: string;
          drift_rate: number;
          food_cost_rate: number;
          gross_margin: number;
          has_policy: boolean;
          list_value: number;
          markup: number;
          max_drift_rate: number;
          max_food_cost_rate: number;
          menu_item_id: string;
          min_margin_amount: number;
          missing: string[];
          net_margin: number;
          net_value: number;
          next_list_value: number;
          next_valid_from: string;
          pending_request: boolean;
          price_level: string;
          price_valid_from: string;
          recipe_id: string;
          recipe_name: string;
          reliability: Database["costing"]["Enums"]["cost_reliability"];
          status: Database["menu"]["Enums"]["menu_item_status"];
          suggested_by_food_cost: number;
          suggested_by_margin: number;
          suggested_list_value: number;
          suggested_to_recover: number;
          suggestion_conflict: string;
          target_food_cost_rate: number;
          variable_costs: number;
          vat_rate: number;
          warn_drift_rate: number;
          warn_food_cost_rate: number;
          warn_margin_amount: number;
        }[];
      };
      item_price_history: {
        Args: { p_menu_item_id: string; p_restaurant_id: string };
        Returns: {
          approved_at: string;
          approved_by_name: string;
          channel_name: string;
          cost_at_set: number;
          follows_brand: boolean;
          list_value: number;
          price_level: string;
          proposed_by_name: string;
          reason: string;
          sale_price_id: string;
          valid_from: string;
          vat_rate: number;
        }[];
      };
      item_sales: {
        Args: { p_from: string; p_menu_item_id?: string; p_restaurant_id: string; p_to: string };
        Returns: {
          channel_id: string;
          charged_amount: number;
          days_sold: number;
          list_amount: number;
          listed_charged_amount: number;
          listed_units: number;
          menu_item_id: string;
          net_amount: number;
          units: number;
        }[];
      };
      item_sales_summary: {
        Args: { p_menu_item_id: string; p_restaurant_id: string };
        Returns: Json;
      };
      item_section: { Args: { p_menu_item_id: string }; Returns: string };
      item_sheet: { Args: { p_menu_item_id: string; p_restaurant_id: string }; Returns: Json };
      items_for_recipes: { Args: { p_recipe_ids: string[] }; Returns: string[] };
      latest_run: { Args: { p_month: string; p_restaurant_id: string }; Returns: string };
      margin_math: {
        Args: {
          p_channel_rate: number;
          p_cost: number;
          p_iibb_rate: number;
          p_list_value: number;
          p_packaging: number;
          p_payment_rate: number;
          p_vat_condition: Database["org"]["Enums"]["vat_condition"];
          p_vat_rate: number;
        };
        Returns: {
          food_cost_rate: number;
          gross_margin: number;
          markup: number;
          net_margin: number;
          net_value: number;
          variable_costs: number;
        }[];
      };
      matrix: {
        Args: {
          p_category_id?: string;
          p_channel_id?: string;
          p_month?: string;
          p_restaurant_id: string;
        };
        Returns: Json;
      };
      matrix_compare: {
        Args: { p_brand_id: string; p_channel_id?: string; p_month?: string };
        Returns: Json;
      };
      menu_has_new_prices: { Args: { p_menu_id: string }; Returns: boolean };
      menu_list_price: {
        Args: { p_menu_id: string; p_menu_item_id: string };
        Returns: {
          channel_fallback: boolean;
          list_value: number;
          sale_price_id: string;
          vat_rate: number;
        }[];
      };
      menu_print: { Args: { p_version_id: string }; Returns: Json };
      menu_sheet: {
        Args: { p_menu_id: string; p_restaurant_id?: string; p_version_id?: string };
        Returns: Json;
      };
      menus_overview: { Args: { p_restaurant_id?: string }; Returns: Json };
      money_text: { Args: { p_value: number }; Returns: string };
      monthly_report_text: { Args: { p_month: string; p_user_id: string }; Returns: string };
      new_item_candidates: {
        Args: { p_restaurant_id: string };
        Returns: {
          category_id: string;
          category_name: string;
          cost_value: number;
          menu_items: number;
          recipe_id: string;
          recipe_name: string;
          reliability: Database["costing"]["Enums"]["cost_reliability"];
          suggested_list_value: number;
          version_number: number;
        }[];
      };
      new_menu_version: { Args: { p_menu_id: string; p_reason: string }; Returns: Json };
      next_sale_price: {
        Args: {
          p_as_of: string;
          p_base_channel_id: string;
          p_channel_id: string;
          p_menu_item_id: string;
          p_restaurant_id: string;
        };
        Returns: {
          list_value: number;
          valid_from: string;
        }[];
      };
      notify_invoice_drift: {
        Args: { p_invoice_id: string; p_recipe_ids: string[]; p_restaurant_ids: string[] };
        Returns: boolean;
      };
      notify_new_red: { Args: { p_alert_id: string }; Returns: undefined };
      process_alert_queue: { Args: { p_limit?: number }; Returns: number };
      propose_prices: { Args: { p_items: Json; p_reason: string }; Returns: Json };
      quadrant_action: {
        Args: { p_exclusive: boolean; p_quadrant: string; p_strategic: boolean };
        Returns: string;
      };
      quadrant_label: { Args: { p_quadrant: string }; Returns: string };
      rate_text: { Args: { p_value: number }; Returns: string };
      resolve_policy: {
        Args: { p_channel_id: string; p_menu_item_id: string; p_restaurant_id: string };
        Returns: {
          grace_days: number;
          max_channel_spread_rate: number;
          max_drift_rate: number;
          max_food_cost_rate: number;
          max_list_value: number;
          min_list_value: number;
          min_margin_amount: number;
          rounding: string;
          target_food_cost_rate: number;
          warn_channel_spread_rate: number;
          warn_drift_rate: number;
          warn_food_cost_rate: number;
          warn_margin_amount: number;
        }[];
      };
      resolve_policy_scope: {
        Args: {
          p_brand_id: string;
          p_category_id: string;
          p_channel_id: string;
          p_group_id: string;
          p_menu_item_id: string;
          p_restaurant_id: string;
        };
        Returns: {
          grace_days: number;
          max_channel_spread_rate: number;
          max_drift_rate: number;
          max_food_cost_rate: number;
          max_list_value: number;
          min_list_value: number;
          min_margin_amount: number;
          rounding: string;
          target_food_cost_rate: number;
          warn_channel_spread_rate: number;
          warn_drift_rate: number;
          warn_food_cost_rate: number;
          warn_margin_amount: number;
        }[];
      };
      resolve_sale_price: {
        Args: {
          p_as_of: string;
          p_base_channel_id?: string;
          p_channel_id: string;
          p_menu_item_id: string;
          p_restaurant_id: string;
        };
        Returns: {
          channel_fallback: boolean;
          list_value: number;
          price_level: string;
          sale_price_id: string;
          valid_from: string;
          vat_rate: number;
        }[];
      };
      resolve_terms: {
        Args: { p_as_of: string; p_channel_id: string; p_restaurant_id: string };
        Returns: {
          channel_fee_rate: number;
          channel_id: string;
          created_at: string;
          created_by: string | null;
          currency: string;
          entry_number: number;
          group_id: string;
          id: string;
          iibb_rate: number;
          in_use: boolean;
          packaging_amount: number;
          payment_fee_rate: number;
          restaurant_id: string;
          valid_from: string;
        };
        SetofOptions: {
          from: "*";
          to: "channel_terms";
          isOneToOne: true;
          isSetofReturn: false;
        };
      };
      restaurant_channels: {
        Args: { p_restaurant_id: string };
        Returns: {
          channel_id: string;
          code: string;
          is_base: boolean;
          name: string;
        }[];
      };
      restaurant_vat: {
        Args: { p_restaurant_id: string };
        Returns: Database["org"]["Enums"]["vat_condition"];
      };
      round_list_value: { Args: { p_rounding: string; p_value: number }; Returns: number };
      sales_kpis: { Args: { p_month?: string; p_restaurant_id: string }; Returns: Json };
      sales_summary: { Args: { p_month: string; p_restaurant_id: string }; Returns: Json };
      save_item_sheet: { Args: { p_changes: Json; p_id: string; p_reason: string }; Returns: Json };
      save_menu_draft: {
        Args: { p_changes: Json; p_reason: string; p_version_id: string };
        Returns: Json;
      };
      save_menu_item: { Args: { p_changes: Json; p_id: string; p_reason: string }; Returns: Json };
      save_policy: { Args: { p_policy: Json; p_reason: string }; Returns: Json };
      save_service_periods: {
        Args: { p_changes: Json; p_group_id: string; p_reason: string };
        Returns: Json;
      };
      save_settings: {
        Args: { p_changes: Json; p_group_id: string; p_reason: string; p_restaurant_id: string };
        Returns: Json;
      };
      send_monthly_reports: { Args: { p_month?: string }; Returns: number };
      send_weekly_reports: { Args: { p_week_start?: string }; Returns: number };
      set_alert_status: {
        Args: {
          p_alert_id: string;
          p_assignee_id?: string;
          p_reason: string;
          p_snoozed_until?: string;
          p_status: Database["menu"]["Enums"]["alert_status"];
        };
        Returns: Json;
      };
      set_channel_terms: {
        Args: {
          p_channel_fee_rate: number;
          p_channel_id: string;
          p_iibb_rate: number;
          p_packaging_amount: number;
          p_payment_fee_rate: number;
          p_reason: string;
          p_restaurant_id: string;
          p_valid_from: string;
        };
        Returns: Json;
      };
      set_menu_item_components: {
        Args: { p_components: Json; p_id: string; p_reason: string };
        Returns: Json;
      };
      set_menu_item_tag: {
        Args: {
          p_id: string;
          p_on: boolean;
          p_reason: string;
          p_tag: Database["menu"]["Enums"]["menu_tag"];
        };
        Returns: Json;
      };
      settings: { Args: { p_group_id: string; p_restaurant_id?: string }; Returns: Json };
      sold_in: { Args: { p_recipe_id: string; p_restaurant_id: string }; Returns: boolean };
      submit_menu_version: { Args: { p_reason: string; p_version_id: string }; Returns: Json };
      suggested_list_values: {
        Args: {
          p_cost: number;
          p_cost_at_set: number;
          p_max_list_value: number;
          p_min_list_value: number;
          p_min_margin: number;
          p_net_at_set: number;
          p_packaging: number;
          p_rounding: string;
          p_target_fc: number;
          p_variable_rate: number;
          p_vat_condition: Database["org"]["Enums"]["vat_condition"];
          p_vat_rate: number;
        };
        Returns: {
          by_food_cost: number;
          by_margin: number;
          conflict: string;
          recommended: number;
          to_recover: number;
        }[];
      };
      upsert_policy: {
        Args: {
          p_category_id: string;
          p_fields: Json;
          p_group_id: string;
          p_level: Database["menu"]["Enums"]["policy_level"];
        };
        Returns: undefined;
      };
      version_diff: { Args: { p_version_id: string }; Returns: Json };
      version_lines: {
        Args: { p_for_freeze?: boolean; p_version_id: string; p_with_allergens?: boolean };
        Returns: {
          allergens: Json;
          channel_fallback: boolean;
          code: string;
          description: string;
          display_name: string;
          gluten_free: boolean;
          item_status: Database["menu"]["Enums"]["menu_item_status"];
          list_value: number;
          listed_on: string;
          menu_item_id: string;
          recipe_id: string;
          sale_price_id: string;
          section: string;
          sort_order: number;
          vat_rate: number;
        }[];
      };
      versions_allergens: {
        Args: { p_version_ids: string[] };
        Returns: {
          allergens: Json;
          gluten_free: boolean;
          recipe_version_id: string;
        }[];
      };
      visible_brand_ids: { Args: { p_permission: string }; Returns: string[] };
      weekly_report_text: { Args: { p_user_id: string; p_week_start: string }; Returns: string };
      weighted_food_cost: { Args: { p_rows: Json }; Returns: number };
    };
    Enums: {
      alert_kind:
        | "mapping_missing"
        | "no_recipe"
        | "no_price"
        | "cost_drift"
        | "food_cost_high"
        | "margin_below_floor"
        | "channel_unprofitable"
        | "price_inconsistent"
        | "discount_leak"
        | "popularity_drop"
        | "puzzle_low_exposure"
        | "quadrant_change"
        | "cover_margin_low"
        | "theoretical_vs_actual"
        | "stale_data"
        | "pos_name_changed";
      alert_severity: "red" | "yellow" | "info";
      alert_status: "open" | "seen" | "assigned" | "snoozed" | "resolved";
      component_kind: "base" | "variant" | "side" | "modifier";
      menu_item_status: "active" | "seasonal" | "trial" | "retired";
      menu_tag:
        | "flagship"
        | "traffic_builder"
        | "margin_maker"
        | "complement"
        | "starter"
        | "seasonal"
        | "experimental"
        | "retire_candidate";
      policy_level: "group" | "brand" | "restaurant" | "category" | "item";
    };
    CompositeTypes: {
      [_ in never]: never;
    };
  };
  org: {
    Tables: {
      areas: {
        Row: {
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          group_id: string;
          id: string;
          is_active: boolean;
          name: string;
          restaurant_id: string;
          updated_at: string;
          updated_by: string | null;
        };
        ComputedFields: never;
        Insert: {
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id: string;
          id?: string;
          is_active?: boolean;
          name: string;
          restaurant_id: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Update: {
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id?: string;
          id?: string;
          is_active?: boolean;
          name?: string;
          restaurant_id?: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Relationships: [
          {
            foreignKeyName: "areas_group_id_fkey";
            columns: ["group_id"];
            isOneToOne: false;
            referencedRelation: "groups";
            referencedColumns: ["id"];
          },
          {
            foreignKeyName: "areas_restaurant_fkey";
            columns: ["restaurant_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "restaurants";
            referencedColumns: ["id", "group_id"];
          },
        ];
      };
      brands: {
        Row: {
          code: string;
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          group_id: string;
          id: string;
          name: string;
          number: number;
          short_name: string;
          status: Database["org"]["Enums"]["unit_status"];
          updated_at: string;
          updated_by: string | null;
        };
        ComputedFields: never;
        Insert: {
          code: string;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id: string;
          id?: string;
          name: string;
          number: number;
          short_name: string;
          status?: Database["org"]["Enums"]["unit_status"];
          updated_at?: string;
          updated_by?: string | null;
        };
        Update: {
          code?: string;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id?: string;
          id?: string;
          name?: string;
          number?: number;
          short_name?: string;
          status?: Database["org"]["Enums"]["unit_status"];
          updated_at?: string;
          updated_by?: string | null;
        };
        Relationships: [
          {
            foreignKeyName: "brands_group_id_fkey";
            columns: ["group_id"];
            isOneToOne: false;
            referencedRelation: "groups";
            referencedColumns: ["id"];
          },
        ];
      };
      groups: {
        Row: {
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          id: string;
          legal_name: string | null;
          name: string;
          status: Database["org"]["Enums"]["unit_status"];
          tax_id: string | null;
          updated_at: string;
          updated_by: string | null;
        };
        ComputedFields: never;
        Insert: {
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          id?: string;
          legal_name?: string | null;
          name: string;
          status?: Database["org"]["Enums"]["unit_status"];
          tax_id?: string | null;
          updated_at?: string;
          updated_by?: string | null;
        };
        Update: {
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          id?: string;
          legal_name?: string | null;
          name?: string;
          status?: Database["org"]["Enums"]["unit_status"];
          tax_id?: string | null;
          updated_at?: string;
          updated_by?: string | null;
        };
        Relationships: [];
      };
      legal_entities: {
        Row: {
          activity_start: string | null;
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          electronic_domicile: string | null;
          fiscal_locality: string | null;
          fiscal_postal_code: string | null;
          fiscal_province: string | null;
          fiscal_street: string | null;
          gross_income_number: string | null;
          gross_income_province: string | null;
          gross_income_regime: Database["org"]["Enums"]["gross_income_regime"] | null;
          group_id: string;
          id: string;
          income_tax: Database["org"]["Enums"]["income_tax_status"] | null;
          is_employer: boolean;
          is_perception_agent: boolean;
          is_withholding_agent: boolean;
          legal_form: Database["org"]["Enums"]["legal_form"] | null;
          name: string;
          tax_id: string;
          trade_name: string | null;
          updated_at: string;
          updated_by: string | null;
          vat_condition: Database["org"]["Enums"]["vat_condition"];
          legal_entity_missing: string[] | null;
        };
        ComputedFields: "legal_entity_missing";
        Insert: {
          activity_start?: string | null;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          electronic_domicile?: string | null;
          fiscal_locality?: string | null;
          fiscal_postal_code?: string | null;
          fiscal_province?: string | null;
          fiscal_street?: string | null;
          gross_income_number?: string | null;
          gross_income_province?: string | null;
          gross_income_regime?: Database["org"]["Enums"]["gross_income_regime"] | null;
          group_id: string;
          id?: string;
          income_tax?: Database["org"]["Enums"]["income_tax_status"] | null;
          is_employer?: boolean;
          is_perception_agent?: boolean;
          is_withholding_agent?: boolean;
          legal_form?: Database["org"]["Enums"]["legal_form"] | null;
          name: string;
          tax_id: string;
          trade_name?: string | null;
          updated_at?: string;
          updated_by?: string | null;
          vat_condition: Database["org"]["Enums"]["vat_condition"];
        };
        Update: {
          activity_start?: string | null;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          electronic_domicile?: string | null;
          fiscal_locality?: string | null;
          fiscal_postal_code?: string | null;
          fiscal_province?: string | null;
          fiscal_street?: string | null;
          gross_income_number?: string | null;
          gross_income_province?: string | null;
          gross_income_regime?: Database["org"]["Enums"]["gross_income_regime"] | null;
          group_id?: string;
          id?: string;
          income_tax?: Database["org"]["Enums"]["income_tax_status"] | null;
          is_employer?: boolean;
          is_perception_agent?: boolean;
          is_withholding_agent?: boolean;
          legal_form?: Database["org"]["Enums"]["legal_form"] | null;
          name?: string;
          tax_id?: string;
          trade_name?: string | null;
          updated_at?: string;
          updated_by?: string | null;
          vat_condition?: Database["org"]["Enums"]["vat_condition"];
        };
        Relationships: [
          {
            foreignKeyName: "legal_entities_fiscal_province_fkey";
            columns: ["fiscal_province"];
            isOneToOne: false;
            referencedRelation: "provinces";
            referencedColumns: ["code"];
          },
          {
            foreignKeyName: "legal_entities_gross_income_province_fkey";
            columns: ["gross_income_province"];
            isOneToOne: false;
            referencedRelation: "provinces";
            referencedColumns: ["code"];
          },
          {
            foreignKeyName: "legal_entities_group_id_fkey";
            columns: ["group_id"];
            isOneToOne: false;
            referencedRelation: "groups";
            referencedColumns: ["id"];
          },
        ];
      };
      legal_entity_accounts: {
        Row: {
          account_number: string | null;
          alias: string | null;
          bank: string | null;
          card_last4: string | null;
          cbu: string | null;
          created_at: string;
          created_by: string | null;
          currency: string;
          deleted_at: string | null;
          deleted_by: string | null;
          group_id: string;
          id: string;
          is_active: boolean;
          kind: Database["org"]["Enums"]["account_kind"];
          legal_entity_id: string;
          name: string;
          updated_at: string;
          updated_by: string | null;
        };
        ComputedFields: never;
        Insert: {
          account_number?: string | null;
          alias?: string | null;
          bank?: string | null;
          card_last4?: string | null;
          cbu?: string | null;
          created_at?: string;
          created_by?: string | null;
          currency?: string;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id: string;
          id?: string;
          is_active?: boolean;
          kind: Database["org"]["Enums"]["account_kind"];
          legal_entity_id: string;
          name: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Update: {
          account_number?: string | null;
          alias?: string | null;
          bank?: string | null;
          card_last4?: string | null;
          cbu?: string | null;
          created_at?: string;
          created_by?: string | null;
          currency?: string;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id?: string;
          id?: string;
          is_active?: boolean;
          kind?: Database["org"]["Enums"]["account_kind"];
          legal_entity_id?: string;
          name?: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Relationships: [
          {
            foreignKeyName: "legal_entity_accounts_entity_fkey";
            columns: ["legal_entity_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "legal_entities";
            referencedColumns: ["id", "group_id"];
          },
          {
            foreignKeyName: "legal_entity_accounts_group_id_fkey";
            columns: ["group_id"];
            isOneToOne: false;
            referencedRelation: "groups";
            referencedColumns: ["id"];
          },
        ];
      };
      legal_entity_activities: {
        Row: {
          code: string;
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          description: string;
          group_id: string;
          id: string;
          is_primary: boolean;
          legal_entity_id: string;
          updated_at: string;
          updated_by: string | null;
        };
        ComputedFields: never;
        Insert: {
          code: string;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          description: string;
          group_id: string;
          id?: string;
          is_primary?: boolean;
          legal_entity_id: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Update: {
          code?: string;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          description?: string;
          group_id?: string;
          id?: string;
          is_primary?: boolean;
          legal_entity_id?: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Relationships: [
          {
            foreignKeyName: "legal_entity_activities_entity_fkey";
            columns: ["legal_entity_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "legal_entities";
            referencedColumns: ["id", "group_id"];
          },
        ];
      };
      legal_entity_documents: {
        Row: {
          created_at: string;
          created_by: string | null;
          group_id: string;
          id: string;
          issued_on: string;
          legal_entity_id: string;
          storage_path: string;
        };
        ComputedFields: never;
        Insert: {
          created_at?: string;
          created_by?: string | null;
          group_id: string;
          id?: string;
          issued_on: string;
          legal_entity_id: string;
          storage_path: string;
        };
        Update: {
          created_at?: string;
          created_by?: string | null;
          group_id?: string;
          id?: string;
          issued_on?: string;
          legal_entity_id?: string;
          storage_path?: string;
        };
        Relationships: [
          {
            foreignKeyName: "legal_entity_documents_entity_fkey";
            columns: ["legal_entity_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "legal_entities";
            referencedColumns: ["id", "group_id"];
          },
        ];
      };
      mail_accounts: {
        Row: {
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          from_address: string;
          group_id: string;
          id: string;
          is_primary: boolean;
          name: string;
          smtp_host: string;
          smtp_port: number;
          status: Database["org"]["Enums"]["mail_status"];
          status_checked_at: string | null;
          status_detail: string | null;
          updated_at: string;
          updated_by: string | null;
          username: string;
          vault_secret_id: string | null;
        };
        ComputedFields: never;
        Insert: {
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          from_address: string;
          group_id: string;
          id?: string;
          is_primary?: boolean;
          name: string;
          smtp_host: string;
          smtp_port: number;
          status?: Database["org"]["Enums"]["mail_status"];
          status_checked_at?: string | null;
          status_detail?: string | null;
          updated_at?: string;
          updated_by?: string | null;
          username: string;
          vault_secret_id?: string | null;
        };
        Update: {
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          from_address?: string;
          group_id?: string;
          id?: string;
          is_primary?: boolean;
          name?: string;
          smtp_host?: string;
          smtp_port?: number;
          status?: Database["org"]["Enums"]["mail_status"];
          status_checked_at?: string | null;
          status_detail?: string | null;
          updated_at?: string;
          updated_by?: string | null;
          username?: string;
          vault_secret_id?: string | null;
        };
        Relationships: [
          {
            foreignKeyName: "mail_accounts_group_id_fkey";
            columns: ["group_id"];
            isOneToOne: false;
            referencedRelation: "groups";
            referencedColumns: ["id"];
          },
        ];
      };
      provinces: {
        Row: {
          code: string;
          name: string;
        };
        ComputedFields: never;
        Insert: {
          code: string;
          name: string;
        };
        Update: {
          code?: string;
          name?: string;
        };
        Relationships: [];
      };
      restaurant_legal_entities: {
        Row: {
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          group_id: string;
          id: string;
          legal_entity_id: string;
          restaurant_id: string;
          updated_at: string;
          updated_by: string | null;
          valid_from: string;
        };
        ComputedFields: never;
        Insert: {
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id: string;
          id?: string;
          legal_entity_id: string;
          restaurant_id: string;
          updated_at?: string;
          updated_by?: string | null;
          valid_from: string;
        };
        Update: {
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id?: string;
          id?: string;
          legal_entity_id?: string;
          restaurant_id?: string;
          updated_at?: string;
          updated_by?: string | null;
          valid_from?: string;
        };
        Relationships: [
          {
            foreignKeyName: "restaurant_legal_entities_entity_fkey";
            columns: ["legal_entity_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "legal_entities";
            referencedColumns: ["id", "group_id"];
          },
          {
            foreignKeyName: "restaurant_legal_entities_restaurant_fkey";
            columns: ["restaurant_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "restaurants";
            referencedColumns: ["id", "group_id"];
          },
        ];
      };
      restaurant_month_targets: {
        Row: {
          created_at: string;
          created_by: string | null;
          currency: string;
          deleted_at: string | null;
          deleted_by: string | null;
          expected_covers: number;
          fixed_costs_amount: number;
          group_id: string;
          id: string;
          month: string;
          restaurant_id: string;
          target_profit_amount: number;
          updated_at: string;
          updated_by: string | null;
        };
        ComputedFields: never;
        Insert: {
          created_at?: string;
          created_by?: string | null;
          currency?: string;
          deleted_at?: string | null;
          deleted_by?: string | null;
          expected_covers: number;
          fixed_costs_amount: number;
          group_id: string;
          id?: string;
          month: string;
          restaurant_id: string;
          target_profit_amount: number;
          updated_at?: string;
          updated_by?: string | null;
        };
        Update: {
          created_at?: string;
          created_by?: string | null;
          currency?: string;
          deleted_at?: string | null;
          deleted_by?: string | null;
          expected_covers?: number;
          fixed_costs_amount?: number;
          group_id?: string;
          id?: string;
          month?: string;
          restaurant_id?: string;
          target_profit_amount?: number;
          updated_at?: string;
          updated_by?: string | null;
        };
        Relationships: [
          {
            foreignKeyName: "restaurant_month_targets_group_id_fkey";
            columns: ["group_id"];
            isOneToOne: false;
            referencedRelation: "groups";
            referencedColumns: ["id"];
          },
          {
            foreignKeyName: "restaurant_month_targets_restaurant_fkey";
            columns: ["restaurant_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "restaurants";
            referencedColumns: ["id", "group_id"];
          },
        ];
      };
      restaurants: {
        Row: {
          address: string | null;
          brand_id: string;
          code: string | null;
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          geo_label: string | null;
          geo_status: Database["org"]["Enums"]["geo_status"] | null;
          group_id: string;
          id: string;
          latitude: number | null;
          legal_entity_id: string | null;
          legal_name: string | null;
          locality: string | null;
          longitude: number | null;
          mail_account_id: string | null;
          name: string;
          number: number;
          opened_on: string | null;
          opening: boolean;
          phone: string | null;
          postal_code: string | null;
          predecessor_id: string | null;
          province: string | null;
          site_type: Database["org"]["Enums"]["site_type"];
          status: Database["org"]["Enums"]["unit_status"];
          tax_id: string | null;
          time_zone: string;
          updated_at: string;
          updated_by: string | null;
          zone: string | null;
          restaurant_missing: string[] | null;
        };
        ComputedFields: "restaurant_missing";
        Insert: {
          address?: string | null;
          brand_id: string;
          code?: string | null;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          geo_label?: string | null;
          geo_status?: Database["org"]["Enums"]["geo_status"] | null;
          group_id: string;
          id?: string;
          latitude?: number | null;
          legal_entity_id?: string | null;
          legal_name?: string | null;
          locality?: string | null;
          longitude?: number | null;
          mail_account_id?: string | null;
          name: string;
          number: number;
          opened_on?: string | null;
          opening?: boolean;
          phone?: string | null;
          postal_code?: string | null;
          predecessor_id?: string | null;
          province?: string | null;
          site_type?: Database["org"]["Enums"]["site_type"];
          status?: Database["org"]["Enums"]["unit_status"];
          tax_id?: string | null;
          time_zone?: string;
          updated_at?: string;
          updated_by?: string | null;
          zone?: string | null;
        };
        Update: {
          address?: string | null;
          brand_id?: string;
          code?: string | null;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          geo_label?: string | null;
          geo_status?: Database["org"]["Enums"]["geo_status"] | null;
          group_id?: string;
          id?: string;
          latitude?: number | null;
          legal_entity_id?: string | null;
          legal_name?: string | null;
          locality?: string | null;
          longitude?: number | null;
          mail_account_id?: string | null;
          name?: string;
          number?: number;
          opened_on?: string | null;
          opening?: boolean;
          phone?: string | null;
          postal_code?: string | null;
          predecessor_id?: string | null;
          province?: string | null;
          site_type?: Database["org"]["Enums"]["site_type"];
          status?: Database["org"]["Enums"]["unit_status"];
          tax_id?: string | null;
          time_zone?: string;
          updated_at?: string;
          updated_by?: string | null;
          zone?: string | null;
        };
        Relationships: [
          {
            foreignKeyName: "restaurants_brand_fkey";
            columns: ["brand_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "brands";
            referencedColumns: ["id", "group_id"];
          },
          {
            foreignKeyName: "restaurants_group_id_fkey";
            columns: ["group_id"];
            isOneToOne: false;
            referencedRelation: "groups";
            referencedColumns: ["id"];
          },
          {
            foreignKeyName: "restaurants_legal_entity_fkey";
            columns: ["legal_entity_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "legal_entities";
            referencedColumns: ["id", "group_id"];
          },
          {
            foreignKeyName: "restaurants_mail_account_fkey";
            columns: ["mail_account_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "mail_accounts";
            referencedColumns: ["id", "group_id"];
          },
          {
            foreignKeyName: "restaurants_predecessor_id_fkey";
            columns: ["predecessor_id"];
            isOneToOne: false;
            referencedRelation: "restaurants";
            referencedColumns: ["id"];
          },
          {
            foreignKeyName: "restaurants_province_fkey";
            columns: ["province"];
            isOneToOne: false;
            referencedRelation: "provinces";
            referencedColumns: ["code"];
          },
          {
            foreignKeyName: "restaurants_time_zone_fkey";
            columns: ["time_zone"];
            isOneToOne: false;
            referencedRelation: "time_zones";
            referencedColumns: ["code"];
          },
        ];
      };
      time_zones: {
        Row: {
          code: string;
        };
        ComputedFields: never;
        Insert: {
          code: string;
        };
        Update: {
          code?: string;
        };
        Relationships: [];
      };
    };
    Views: {
      [_ in never]: never;
    };
    Functions: {
      add_legal_entity_document: {
        Args: { p_issued_on: string; p_legal_entity_id: string; p_storage_path: string };
        Returns: string;
      };
      apply_transfer: { Args: { p_request_id: string }; Returns: undefined };
      archive_mail_account: { Args: { p_id: string; p_reason: string }; Returns: Json };
      brand_code: { Args: { p_number: number; p_word: string }; Returns: string };
      brand_word: { Args: { p_brand_code: string }; Returns: string };
      can_manage_mail_account: { Args: { p_id: string }; Returns: boolean };
      can_read_document: { Args: { p_name: string; p_owner: string }; Returns: boolean };
      can_see_legal_entity: { Args: { p_legal_entity_id: string }; Returns: boolean };
      can_upload_document: { Args: { p_name: string }; Returns: boolean };
      check_keys: { Args: { p_allowed: string[]; p_changes: Json }; Returns: undefined };
      close_restaurant: { Args: { p_id: string; p_reason: string }; Returns: undefined };
      code_word: { Args: { p_text: string }; Returns: string };
      create_area: {
        Args: { p_name: string; p_reason: string; p_restaurant_id: string };
        Returns: string;
      };
      create_brand: {
        Args: {
          p_code_word: string;
          p_group_id: string;
          p_name: string;
          p_reason: string;
          p_short_name: string;
        };
        Returns: string;
      };
      create_legal_entity: {
        Args: {
          p_group_id: string;
          p_name: string;
          p_reason: string;
          p_tax_id: string;
          p_vat_condition: string;
        };
        Returns: string;
      };
      create_restaurant: {
        Args: {
          p_brand_id: string;
          p_reason: string;
          p_site_type: Database["org"]["Enums"]["site_type"];
          p_zone: string;
        };
        Returns: string;
      };
      document_parts: {
        Args: { p_name: string };
        Returns: {
          group_id: string;
          legal_entity_id: string;
        }[];
      };
      document_status: { Args: { p_issued_on: string }; Returns: string };
      legal_entity_missing: {
        Args: {
          p_e: Omit<
            Database["org"]["Tables"]["legal_entities"]["Row"],
            Database["org"]["Tables"]["legal_entities"]["ComputedFields"]
          >;
        };
        Returns: string[];
      };
      legal_entity_sheet_stamp_internal: { Args: { p_id: string }; Returns: string };
      legal_entity_sheet_state: { Args: { p_id: string }; Returns: Json };
      peek_brand_code: { Args: { p_group_id: string; p_word: string }; Returns: string };
      peek_restaurant: { Args: { p_brand_id: string; p_zone: string }; Returns: Json };
      reopen_restaurant: { Args: { p_id: string; p_reason: string }; Returns: undefined };
      request_transfer: {
        Args: {
          p_new_name: string;
          p_reason: string;
          p_restaurant_id: string;
          p_target_brand_id: string;
        };
        Returns: Json;
      };
      require: { Args: { p_action: string; p_allowed: boolean }; Returns: undefined };
      restaurant_code: { Args: { p_brand_code: string; p_number: number }; Returns: string };
      restaurant_data_internal: { Args: { p_id: string }; Returns: string };
      restaurant_missing: {
        Args: {
          p_r: Omit<
            Database["org"]["Tables"]["restaurants"]["Row"],
            Database["org"]["Tables"]["restaurants"]["ComputedFields"]
          >;
        };
        Returns: string[];
      };
      restaurant_name: { Args: { p_short_name: string; p_zone: string }; Returns: string };
      restaurant_sheet_stamp_internal: { Args: { p_id: string }; Returns: string };
      restaurant_sheet_state: { Args: { p_id: string }; Returns: Json };
      save_legal_entity_accounts: {
        Args: { p_changes: Json; p_legal_entity_id: string; p_reason: string };
        Returns: Json;
      };
      save_legal_entity_sheet: {
        Args: { p_changes: Json; p_expected_stamp: string; p_id: string; p_reason: string };
        Returns: Json;
      };
      save_mail_account: {
        Args: {
          p_data: Json;
          p_group_id: string;
          p_id: string;
          p_password: string;
          p_reason: string;
        };
        Returns: Json;
      };
      save_restaurant_sheet: {
        Args: { p_changes: Json; p_expected_stamp: string; p_id: string; p_reason: string };
        Returns: Json;
      };
      set_deleted: {
        Args: { p_deleted: boolean; p_id: string; p_reason: string; p_table: string };
        Returns: undefined;
      };
      set_month_targets: {
        Args: {
          p_expected_covers: number;
          p_fixed_costs_amount: number;
          p_month: string;
          p_reason: string;
          p_restaurant_id: string;
          p_target_profit_amount: number;
        };
        Returns: Json;
      };
      set_restaurant_legal_entity: {
        Args: { p_legal_entity_id: string; p_reason: string; p_restaurant_id: string };
        Returns: undefined;
      };
      set_restaurant_mail_account: {
        Args: { p_mail_account_id: string; p_reason: string; p_restaurant_id: string };
        Returns: Json;
      };
      text_or: { Args: { p_key: string; p_obj: Json; p_old: string }; Returns: string };
      update_area: {
        Args: { p_changes: Json; p_id: string; p_reason: string };
        Returns: undefined;
      };
      update_brand: {
        Args: { p_changes: Json; p_id: string; p_reason: string };
        Returns: undefined;
      };
      update_group: {
        Args: { p_changes: Json; p_id: string; p_reason: string };
        Returns: undefined;
      };
      update_legal_entity: {
        Args: { p_changes: Json; p_id: string; p_reason: string };
        Returns: undefined;
      };
      update_restaurant: {
        Args: { p_changes: Json; p_id: string; p_reason: string };
        Returns: undefined;
      };
    };
    Enums: {
      account_kind: "cash" | "bank" | "card";
      geo_status: "found" | "not_found";
      gross_income_regime: "multilateral" | "local" | "exempt";
      income_tax_status: "registered" | "exempt" | "not_subject";
      legal_form: "srl" | "sa" | "sas" | "person";
      mail_status: "untested" | "connected" | "failing";
      site_type: "restaurant" | "central_kitchen" | "production_unit";
      unit_status: "active" | "inactive";
      vat_condition: "registered" | "monotax" | "exempt";
    };
    CompositeTypes: {
      [_ in never]: never;
    };
  };
  production: {
    Tables: {
      alert_events: {
        Row: {
          alert_id: string;
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          event: string;
          group_id: string;
          id: string;
          note: string | null;
          restaurant_id: string;
          updated_at: string;
          updated_by: string | null;
        };
        ComputedFields: never;
        Insert: {
          alert_id: string;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          event: string;
          group_id: string;
          id?: string;
          note?: string | null;
          restaurant_id: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Update: {
          alert_id?: string;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          event?: string;
          group_id?: string;
          id?: string;
          note?: string | null;
          restaurant_id?: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Relationships: [
          {
            foreignKeyName: "alert_events_alert_id_group_id_fkey";
            columns: ["alert_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "alerts";
            referencedColumns: ["id", "group_id"];
          },
        ];
      };
      alerts: {
        Row: {
          batch_id: string | null;
          created_at: string;
          created_by: string | null;
          dedup_key: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          detail: string | null;
          group_id: string;
          id: string;
          item_id: string | null;
          kind: Database["production"]["Enums"]["alert_kind"];
          kitchen_day: string;
          reading_id: string | null;
          resolution: string | null;
          resolved_at: string | null;
          resolved_by: string | null;
          restaurant_id: string;
          run_id: string | null;
          station_id: string | null;
          title: string;
          updated_at: string;
          updated_by: string | null;
        };
        ComputedFields: never;
        Insert: {
          batch_id?: string | null;
          created_at?: string;
          created_by?: string | null;
          dedup_key?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          detail?: string | null;
          group_id: string;
          id?: string;
          item_id?: string | null;
          kind: Database["production"]["Enums"]["alert_kind"];
          kitchen_day: string;
          reading_id?: string | null;
          resolution?: string | null;
          resolved_at?: string | null;
          resolved_by?: string | null;
          restaurant_id: string;
          run_id?: string | null;
          station_id?: string | null;
          title: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Update: {
          batch_id?: string | null;
          created_at?: string;
          created_by?: string | null;
          dedup_key?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          detail?: string | null;
          group_id?: string;
          id?: string;
          item_id?: string | null;
          kind?: Database["production"]["Enums"]["alert_kind"];
          kitchen_day?: string;
          reading_id?: string | null;
          resolution?: string | null;
          resolved_at?: string | null;
          resolved_by?: string | null;
          restaurant_id?: string;
          run_id?: string | null;
          station_id?: string | null;
          title?: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Relationships: [
          {
            foreignKeyName: "alerts_batch_fkey";
            columns: ["batch_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "batches";
            referencedColumns: ["id", "group_id"];
          },
          {
            foreignKeyName: "alerts_item_id_group_id_fkey";
            columns: ["item_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "checklist_template_items";
            referencedColumns: ["id", "group_id"];
          },
          {
            foreignKeyName: "alerts_reading_id_group_id_fkey";
            columns: ["reading_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "temperature_readings";
            referencedColumns: ["id", "group_id"];
          },
          {
            foreignKeyName: "alerts_run_id_group_id_fkey";
            columns: ["run_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "checklist_runs";
            referencedColumns: ["id", "group_id"];
          },
        ];
      };
      batches: {
        Row: {
          closed_at: string | null;
          cooling_attempt: number;
          cooling_waived_reason: string | null;
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          deviation_pending: boolean;
          discard_note: string | null;
          discard_reason: Database["production"]["Enums"]["discard_reason"] | null;
          food_category: string | null;
          group_id: string;
          id: string;
          kitchen_day: string;
          lot_number: string;
          needs_cooking: boolean;
          product_name: string;
          quantity: number;
          recipe_id: string;
          recipe_version_id: string;
          released_with_deviation: boolean;
          reminded_attempt: number;
          request_id: string;
          restaurant_id: string;
          shelf_life_hours: number | null;
          station_id: string;
          status: Database["production"]["Enums"]["batch_status"];
          unit_id: string;
          updated_at: string;
          updated_by: string | null;
        };
        ComputedFields: never;
        Insert: {
          closed_at?: string | null;
          cooling_attempt?: number;
          cooling_waived_reason?: string | null;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          deviation_pending?: boolean;
          discard_note?: string | null;
          discard_reason?: Database["production"]["Enums"]["discard_reason"] | null;
          food_category?: string | null;
          group_id: string;
          id?: string;
          kitchen_day: string;
          lot_number: string;
          needs_cooking: boolean;
          product_name: string;
          quantity: number;
          recipe_id: string;
          recipe_version_id: string;
          released_with_deviation?: boolean;
          reminded_attempt?: number;
          request_id: string;
          restaurant_id: string;
          shelf_life_hours?: number | null;
          station_id: string;
          status?: Database["production"]["Enums"]["batch_status"];
          unit_id: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Update: {
          closed_at?: string | null;
          cooling_attempt?: number;
          cooling_waived_reason?: string | null;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          deviation_pending?: boolean;
          discard_note?: string | null;
          discard_reason?: Database["production"]["Enums"]["discard_reason"] | null;
          food_category?: string | null;
          group_id?: string;
          id?: string;
          kitchen_day?: string;
          lot_number?: string;
          needs_cooking?: boolean;
          product_name?: string;
          quantity?: number;
          recipe_id?: string;
          recipe_version_id?: string;
          released_with_deviation?: boolean;
          reminded_attempt?: number;
          request_id?: string;
          restaurant_id?: string;
          shelf_life_hours?: number | null;
          station_id?: string;
          status?: Database["production"]["Enums"]["batch_status"];
          unit_id?: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Relationships: [];
      };
      checklist_answers: {
        Row: {
          correction_reason: string | null;
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          group_id: string;
          id: string;
          item_id: string;
          late_entry: boolean;
          late_reason: string | null;
          limit_value: number | null;
          measured_at: string;
          note: string | null;
          request_id: string;
          restaurant_id: string;
          result: Database["production"]["Enums"]["answer_result"];
          run_id: string;
          state: Database["production"]["Enums"]["reading_state"] | null;
          supersedes_id: string | null;
          updated_at: string;
          updated_by: string | null;
          value: number | null;
          warn_value: number | null;
        };
        ComputedFields: never;
        Insert: {
          correction_reason?: string | null;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id: string;
          id?: string;
          item_id: string;
          late_entry?: boolean;
          late_reason?: string | null;
          limit_value?: number | null;
          measured_at?: string;
          note?: string | null;
          request_id: string;
          restaurant_id: string;
          result: Database["production"]["Enums"]["answer_result"];
          run_id: string;
          state?: Database["production"]["Enums"]["reading_state"] | null;
          supersedes_id?: string | null;
          updated_at?: string;
          updated_by?: string | null;
          value?: number | null;
          warn_value?: number | null;
        };
        Update: {
          correction_reason?: string | null;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id?: string;
          id?: string;
          item_id?: string;
          late_entry?: boolean;
          late_reason?: string | null;
          limit_value?: number | null;
          measured_at?: string;
          note?: string | null;
          request_id?: string;
          restaurant_id?: string;
          result?: Database["production"]["Enums"]["answer_result"];
          run_id?: string;
          state?: Database["production"]["Enums"]["reading_state"] | null;
          supersedes_id?: string | null;
          updated_at?: string;
          updated_by?: string | null;
          value?: number | null;
          warn_value?: number | null;
        };
        Relationships: [
          {
            foreignKeyName: "checklist_answers_item_id_group_id_fkey";
            columns: ["item_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "checklist_template_items";
            referencedColumns: ["id", "group_id"];
          },
          {
            foreignKeyName: "checklist_answers_run_id_group_id_fkey";
            columns: ["run_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "checklist_runs";
            referencedColumns: ["id", "group_id"];
          },
          {
            foreignKeyName: "checklist_answers_supersedes_id_fkey";
            columns: ["supersedes_id"];
            isOneToOne: false;
            referencedRelation: "checklist_answers";
            referencedColumns: ["id"];
          },
        ];
      };
      checklist_runs: {
        Row: {
          closed_at: string | null;
          closed_by: string | null;
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          group_id: string;
          id: string;
          kind: Database["production"]["Enums"]["checklist_kind"];
          kitchen_day: string;
          restaurant_id: string;
          shift_id: string;
          station_id: string | null;
          template_id: string;
          updated_at: string;
          updated_by: string | null;
        };
        ComputedFields: never;
        Insert: {
          closed_at?: string | null;
          closed_by?: string | null;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id: string;
          id?: string;
          kind: Database["production"]["Enums"]["checklist_kind"];
          kitchen_day: string;
          restaurant_id: string;
          shift_id: string;
          station_id?: string | null;
          template_id: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Update: {
          closed_at?: string | null;
          closed_by?: string | null;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id?: string;
          id?: string;
          kind?: Database["production"]["Enums"]["checklist_kind"];
          kitchen_day?: string;
          restaurant_id?: string;
          shift_id?: string;
          station_id?: string | null;
          template_id?: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Relationships: [
          {
            foreignKeyName: "checklist_runs_shift_id_fkey";
            columns: ["shift_id"];
            isOneToOne: false;
            referencedRelation: "restaurant_shifts";
            referencedColumns: ["id"];
          },
          {
            foreignKeyName: "checklist_runs_template_id_group_id_fkey";
            columns: ["template_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "checklist_templates";
            referencedColumns: ["id", "group_id"];
          },
        ];
      };
      checklist_template_items: {
        Row: {
          asks_value: boolean;
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          group_id: string;
          id: string;
          item_key: string;
          label: string;
          parameter: Database["production"]["Enums"]["parameter"] | null;
          position: number;
          template_id: string;
          updated_at: string;
          updated_by: string | null;
        };
        ComputedFields: never;
        Insert: {
          asks_value?: boolean;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id: string;
          id?: string;
          item_key?: string;
          label: string;
          parameter?: Database["production"]["Enums"]["parameter"] | null;
          position: number;
          template_id: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Update: {
          asks_value?: boolean;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id?: string;
          id?: string;
          item_key?: string;
          label?: string;
          parameter?: Database["production"]["Enums"]["parameter"] | null;
          position?: number;
          template_id?: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Relationships: [
          {
            foreignKeyName: "checklist_template_items_parameter_fkey";
            columns: ["parameter"];
            isOneToOne: false;
            referencedRelation: "safety_defaults";
            referencedColumns: ["parameter"];
          },
          {
            foreignKeyName: "checklist_template_items_template_id_group_id_fkey";
            columns: ["template_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "checklist_templates";
            referencedColumns: ["id", "group_id"];
          },
        ];
      };
      checklist_templates: {
        Row: {
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          group_id: string;
          id: string;
          is_current: boolean;
          kind: Database["production"]["Enums"]["checklist_kind"];
          station_id: string | null;
          updated_at: string;
          updated_by: string | null;
          version: number;
        };
        ComputedFields: never;
        Insert: {
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id: string;
          id?: string;
          is_current?: boolean;
          kind: Database["production"]["Enums"]["checklist_kind"];
          station_id?: string | null;
          updated_at?: string;
          updated_by?: string | null;
          version: number;
        };
        Update: {
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id?: string;
          id?: string;
          is_current?: boolean;
          kind?: Database["production"]["Enums"]["checklist_kind"];
          station_id?: string | null;
          updated_at?: string;
          updated_by?: string | null;
          version?: number;
        };
        Relationships: [];
      };
      cooling_logs: {
        Row: {
          attempt: number;
          batch_id: string;
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          due_at: string | null;
          group_id: string;
          id: string;
          late_entry: boolean;
          late_reason: string | null;
          limit_value: number | null;
          measured_at: string;
          note: string | null;
          overdue: boolean;
          request_id: string;
          restaurant_id: string;
          stage: Database["production"]["Enums"]["cooling_stage"];
          state: Database["production"]["Enums"]["reading_state"];
          updated_at: string;
          updated_by: string | null;
          value: number;
        };
        ComputedFields: never;
        Insert: {
          attempt: number;
          batch_id: string;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          due_at?: string | null;
          group_id: string;
          id?: string;
          late_entry?: boolean;
          late_reason?: string | null;
          limit_value?: number | null;
          measured_at: string;
          note?: string | null;
          overdue?: boolean;
          request_id: string;
          restaurant_id: string;
          stage: Database["production"]["Enums"]["cooling_stage"];
          state: Database["production"]["Enums"]["reading_state"];
          updated_at?: string;
          updated_by?: string | null;
          value: number;
        };
        Update: {
          attempt?: number;
          batch_id?: string;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          due_at?: string | null;
          group_id?: string;
          id?: string;
          late_entry?: boolean;
          late_reason?: string | null;
          limit_value?: number | null;
          measured_at?: string;
          note?: string | null;
          overdue?: boolean;
          request_id?: string;
          restaurant_id?: string;
          stage?: Database["production"]["Enums"]["cooling_stage"];
          state?: Database["production"]["Enums"]["reading_state"];
          updated_at?: string;
          updated_by?: string | null;
          value?: number;
        };
        Relationships: [
          {
            foreignKeyName: "cooling_logs_batch_id_group_id_fkey";
            columns: ["batch_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "batches";
            referencedColumns: ["id", "group_id"];
          },
        ];
      };
      device_sessions: {
        Row: {
          device_id: string;
          ended_at: string | null;
          id: string;
          last_used_at: string;
          started_at: string;
          token_hash: string;
          user_id: string;
        };
        ComputedFields: never;
        Insert: {
          device_id: string;
          ended_at?: string | null;
          id?: string;
          last_used_at?: string;
          started_at?: string;
          token_hash: string;
          user_id: string;
        };
        Update: {
          device_id?: string;
          ended_at?: string | null;
          id?: string;
          last_used_at?: string;
          started_at?: string;
          token_hash?: string;
          user_id?: string;
        };
        Relationships: [
          {
            foreignKeyName: "device_sessions_device_id_fkey";
            columns: ["device_id"];
            isOneToOne: false;
            referencedRelation: "devices";
            referencedColumns: ["id"];
          },
        ];
      };
      devices: {
        Row: {
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          failed_count: number;
          failed_since: string | null;
          group_id: string;
          id: string;
          name: string;
          restaurant_id: string;
          station_id: string;
          token_hash: string;
          updated_at: string;
          updated_by: string | null;
        };
        ComputedFields: never;
        Insert: {
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          failed_count?: number;
          failed_since?: string | null;
          group_id: string;
          id?: string;
          name: string;
          restaurant_id: string;
          station_id: string;
          token_hash: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Update: {
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          failed_count?: number;
          failed_since?: string | null;
          group_id?: string;
          id?: string;
          name?: string;
          restaurant_id?: string;
          station_id?: string;
          token_hash?: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Relationships: [];
      };
      labels: {
        Row: {
          batch_id: string;
          copy_number: number;
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          expires_at: string;
          group_id: string;
          id: string;
          made_at: string;
          made_by_name: string;
          request_id: string;
          restaurant_id: string;
          updated_at: string;
          updated_by: string | null;
        };
        ComputedFields: never;
        Insert: {
          batch_id: string;
          copy_number: number;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          expires_at: string;
          group_id: string;
          id?: string;
          made_at: string;
          made_by_name: string;
          request_id: string;
          restaurant_id: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Update: {
          batch_id?: string;
          copy_number?: number;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          expires_at?: string;
          group_id?: string;
          id?: string;
          made_at?: string;
          made_by_name?: string;
          request_id?: string;
          restaurant_id?: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Relationships: [
          {
            foreignKeyName: "labels_batch_id_group_id_fkey";
            columns: ["batch_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "batches";
            referencedColumns: ["id", "group_id"];
          },
        ];
      };
      push_queue: {
        Row: {
          alert_id: string;
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          id: string;
          sent_at: string | null;
          subscription_id: string;
          updated_at: string;
          updated_by: string | null;
          user_id: string;
        };
        ComputedFields: never;
        Insert: {
          alert_id: string;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          id?: string;
          sent_at?: string | null;
          subscription_id: string;
          updated_at?: string;
          updated_by?: string | null;
          user_id: string;
        };
        Update: {
          alert_id?: string;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          id?: string;
          sent_at?: string | null;
          subscription_id?: string;
          updated_at?: string;
          updated_by?: string | null;
          user_id?: string;
        };
        Relationships: [
          {
            foreignKeyName: "push_queue_alert_id_fkey";
            columns: ["alert_id"];
            isOneToOne: false;
            referencedRelation: "alerts";
            referencedColumns: ["id"];
          },
          {
            foreignKeyName: "push_queue_subscription_id_fkey";
            columns: ["subscription_id"];
            isOneToOne: false;
            referencedRelation: "push_subscriptions";
            referencedColumns: ["id"];
          },
        ];
      };
      push_subscriptions: {
        Row: {
          auth_secret: string;
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          endpoint: string;
          id: string;
          p256dh: string;
          updated_at: string;
          updated_by: string | null;
          user_id: string;
        };
        ComputedFields: never;
        Insert: {
          auth_secret: string;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          endpoint: string;
          id?: string;
          p256dh: string;
          updated_at?: string;
          updated_by?: string | null;
          user_id: string;
        };
        Update: {
          auth_secret?: string;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          endpoint?: string;
          id?: string;
          p256dh?: string;
          updated_at?: string;
          updated_by?: string | null;
          user_id?: string;
        };
        Relationships: [];
      };
      restaurant_checklist_items: {
        Row: {
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          group_id: string;
          id: string;
          is_enabled: boolean;
          item_key: string;
          restaurant_id: string;
          updated_at: string;
          updated_by: string | null;
        };
        ComputedFields: never;
        Insert: {
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id: string;
          id?: string;
          is_enabled: boolean;
          item_key: string;
          restaurant_id: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Update: {
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id?: string;
          id?: string;
          is_enabled?: boolean;
          item_key?: string;
          restaurant_id?: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Relationships: [];
      };
      restaurant_shifts: {
        Row: {
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          ends_at: string;
          group_id: string;
          id: string;
          is_active: boolean;
          name: string;
          restaurant_id: string;
          schedule_changed_at: string | null;
          starts_at: string;
          updated_at: string;
          updated_by: string | null;
          weekdays: number[];
        };
        ComputedFields: never;
        Insert: {
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          ends_at: string;
          group_id: string;
          id?: string;
          is_active?: boolean;
          name: string;
          restaurant_id: string;
          schedule_changed_at?: string | null;
          starts_at: string;
          updated_at?: string;
          updated_by?: string | null;
          weekdays?: number[];
        };
        Update: {
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          ends_at?: string;
          group_id?: string;
          id?: string;
          is_active?: boolean;
          name?: string;
          restaurant_id?: string;
          schedule_changed_at?: string | null;
          starts_at?: string;
          updated_at?: string;
          updated_by?: string | null;
          weekdays?: number[];
        };
        Relationships: [];
      };
      restaurant_stations: {
        Row: {
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          group_id: string;
          id: string;
          is_enabled: boolean;
          restaurant_id: string;
          station_id: string;
          updated_at: string;
          updated_by: string | null;
        };
        ComputedFields: never;
        Insert: {
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id: string;
          id?: string;
          is_enabled?: boolean;
          restaurant_id: string;
          station_id: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Update: {
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id?: string;
          id?: string;
          is_enabled?: boolean;
          restaurant_id?: string;
          station_id?: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Relationships: [];
      };
      safety_defaults: {
        Row: {
          direction: Database["production"]["Enums"]["limit_direction"];
          limit_value: number;
          parameter: Database["production"]["Enums"]["parameter"];
          unit: string;
        };
        ComputedFields: never;
        Insert: {
          direction: Database["production"]["Enums"]["limit_direction"];
          limit_value: number;
          parameter: Database["production"]["Enums"]["parameter"];
          unit: string;
        };
        Update: {
          direction?: Database["production"]["Enums"]["limit_direction"];
          limit_value?: number;
          parameter?: Database["production"]["Enums"]["parameter"];
          unit?: string;
        };
        Relationships: [];
      };
      safety_settings: {
        Row: {
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          group_id: string;
          id: string;
          limit_value: number;
          parameter: Database["production"]["Enums"]["parameter"];
          pending_validation: boolean;
          restaurant_id: string;
          updated_at: string;
          updated_by: string | null;
          valid_from: string;
          warn_value: number | null;
        };
        ComputedFields: never;
        Insert: {
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id: string;
          id?: string;
          limit_value: number;
          parameter: Database["production"]["Enums"]["parameter"];
          pending_validation?: boolean;
          restaurant_id: string;
          updated_at?: string;
          updated_by?: string | null;
          valid_from?: string;
          warn_value?: number | null;
        };
        Update: {
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id?: string;
          id?: string;
          limit_value?: number;
          parameter?: Database["production"]["Enums"]["parameter"];
          pending_validation?: boolean;
          restaurant_id?: string;
          updated_at?: string;
          updated_by?: string | null;
          valid_from?: string;
          warn_value?: number | null;
        };
        Relationships: [
          {
            foreignKeyName: "safety_settings_parameter_fkey";
            columns: ["parameter"];
            isOneToOne: false;
            referencedRelation: "safety_defaults";
            referencedColumns: ["parameter"];
          },
        ];
      };
      temperature_readings: {
        Row: {
          batch_id: string | null;
          correction_reason: string | null;
          corrective_action: string | null;
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          food_category: string | null;
          group_id: string;
          id: string;
          kind: Database["production"]["Enums"]["reading_kind"];
          kitchen_day: string;
          late_entry: boolean;
          late_reason: string | null;
          limit_value: number | null;
          measured_at: string;
          request_id: string;
          restaurant_id: string;
          state: Database["production"]["Enums"]["reading_state"];
          station_id: string;
          subject: string;
          supersedes_id: string | null;
          updated_at: string;
          updated_by: string | null;
          value: number;
          warn_value: number | null;
        };
        ComputedFields: never;
        Insert: {
          batch_id?: string | null;
          correction_reason?: string | null;
          corrective_action?: string | null;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          food_category?: string | null;
          group_id: string;
          id?: string;
          kind: Database["production"]["Enums"]["reading_kind"];
          kitchen_day: string;
          late_entry?: boolean;
          late_reason?: string | null;
          limit_value?: number | null;
          measured_at?: string;
          request_id: string;
          restaurant_id: string;
          state: Database["production"]["Enums"]["reading_state"];
          station_id: string;
          subject: string;
          supersedes_id?: string | null;
          updated_at?: string;
          updated_by?: string | null;
          value: number;
          warn_value?: number | null;
        };
        Update: {
          batch_id?: string | null;
          correction_reason?: string | null;
          corrective_action?: string | null;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          food_category?: string | null;
          group_id?: string;
          id?: string;
          kind?: Database["production"]["Enums"]["reading_kind"];
          kitchen_day?: string;
          late_entry?: boolean;
          late_reason?: string | null;
          limit_value?: number | null;
          measured_at?: string;
          request_id?: string;
          restaurant_id?: string;
          state?: Database["production"]["Enums"]["reading_state"];
          station_id?: string;
          subject?: string;
          supersedes_id?: string | null;
          updated_at?: string;
          updated_by?: string | null;
          value?: number;
          warn_value?: number | null;
        };
        Relationships: [
          {
            foreignKeyName: "temperature_readings_batch_fkey";
            columns: ["batch_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "batches";
            referencedColumns: ["id", "group_id"];
          },
          {
            foreignKeyName: "temperature_readings_supersedes_id_fkey";
            columns: ["supersedes_id"];
            isOneToOne: false;
            referencedRelation: "temperature_readings";
            referencedColumns: ["id"];
          },
        ];
      };
      user_pins: {
        Row: {
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          failed_attempts: number;
          id: string;
          lock_count: number;
          locked_until: string | null;
          pin_hash: string | null;
          updated_at: string;
          updated_by: string | null;
          user_id: string;
        };
        ComputedFields: never;
        Insert: {
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          failed_attempts?: number;
          id?: string;
          lock_count?: number;
          locked_until?: string | null;
          pin_hash?: string | null;
          updated_at?: string;
          updated_by?: string | null;
          user_id: string;
        };
        Update: {
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          failed_attempts?: number;
          id?: string;
          lock_count?: number;
          locked_until?: string | null;
          pin_hash?: string | null;
          updated_at?: string;
          updated_by?: string | null;
          user_id?: string;
        };
        Relationships: [];
      };
    };
    Views: {
      [_ in never]: never;
    };
    Functions: {
      alert_recipients: {
        Args: { p_restaurant_id: string };
        Returns: {
          email: string;
          user_id: string;
        }[];
      };
      answer_checklist: {
        Args: { p_args: Json; p_restaurant_id: string; p_station_id: string; p_user_id: string };
        Returns: Json;
      };
      batch_missing: { Args: { p_batch_id: string }; Returns: string[] };
      can_record: { Args: { p_restaurant_id: string; p_user_id: string }; Returns: boolean };
      check_pending: { Args: { p_now?: string }; Returns: undefined };
      clear_pin: {
        Args: { p_reason: string; p_restaurant_id: string; p_user_id: string };
        Returns: Json;
      };
      close_checklist: {
        Args: { p_args: Json; p_restaurant_id: string; p_station_id: string; p_user_id: string };
        Returns: Json;
      };
      decide_batch: {
        Args: { p_batch_id: string; p_decision: string; p_reason: string };
        Returns: Json;
      };
      discard_batch: {
        Args: { p_args: Json; p_restaurant_id: string; p_station_id: string };
        Returns: Json;
      };
      enter_kitchen_context: { Args: { p_user_id: string }; Returns: undefined };
      install_checklists: { Args: { p_group_id: string }; Returns: undefined };
      item_enabled: { Args: { p_item_key: string; p_restaurant_id: string }; Returns: boolean };
      kitchen_access: { Args: { p_restaurant_id: string }; Returns: Json };
      kitchen_day: { Args: { p_at?: string; p_restaurant_id: string }; Returns: string };
      kitchen_gate: {
        Args: { p_action: string; p_args?: Json; p_device_hash: string };
        Returns: Json;
      };
      kitchen_record: {
        Args: { p_action: string; p_args?: Json; p_device_hash: string; p_session_hash: string };
        Returns: Json;
      };
      kitchen_view: {
        Args: { p_args?: Json; p_device_hash: string; p_session_hash: string; p_view: string };
        Returns: Json;
      };
      measured_moment: {
        Args: { p_args: Json; p_restaurant_id: string };
        Returns: Record<string, unknown>;
      };
      my_pin: { Args: Record<PropertyKey, never>; Returns: Json };
      open_alert: {
        Args: {
          p_day: string;
          p_detail: string;
          p_item_id: string;
          p_kind: Database["production"]["Enums"]["alert_kind"];
          p_reading_id: string;
          p_restaurant_id: string;
          p_run_id: string;
          p_station_id: string;
          p_title: string;
        };
        Returns: undefined;
      };
      open_batch: {
        Args: { p_batch_id: string; p_restaurant_id: string; p_station_id: string };
        Returns: {
          closed_at: string | null;
          cooling_attempt: number;
          cooling_waived_reason: string | null;
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          deviation_pending: boolean;
          discard_note: string | null;
          discard_reason: Database["production"]["Enums"]["discard_reason"] | null;
          food_category: string | null;
          group_id: string;
          id: string;
          kitchen_day: string;
          lot_number: string;
          needs_cooking: boolean;
          product_name: string;
          quantity: number;
          recipe_id: string;
          recipe_version_id: string;
          released_with_deviation: boolean;
          reminded_attempt: number;
          request_id: string;
          restaurant_id: string;
          shelf_life_hours: number | null;
          station_id: string;
          status: Database["production"]["Enums"]["batch_status"];
          unit_id: string;
          updated_at: string;
          updated_by: string | null;
        };
        SetofOptions: {
          from: "*";
          to: "batches";
          isOneToOne: true;
          isSetofReturn: false;
        };
      };
      open_batch_alert: {
        Args: {
          p_batch_id: string;
          p_dedup: string;
          p_detail: string;
          p_kind: Database["production"]["Enums"]["alert_kind"];
          p_title: string;
        };
        Returns: undefined;
      };
      open_batches_json: {
        Args: { p_restaurant_id: string; p_station_id: string };
        Returns: Json[];
      };
      open_pending_alert: {
        Args: {
          p_day: string;
          p_dedup: string;
          p_kind: Database["production"]["Enums"]["alert_kind"];
          p_restaurant_id: string;
          p_station_id: string;
          p_title: string;
        };
        Returns: undefined;
      };
      pin_allowed: { Args: { p_user_id: string }; Returns: boolean };
      print_label: {
        Args: { p_args: Json; p_restaurant_id: string; p_station_id: string; p_user_id: string };
        Returns: Json;
      };
      reading_state: {
        Args: {
          p_parameter: Database["production"]["Enums"]["parameter"];
          p_restaurant_id: string;
          p_value: number;
        };
        Returns: {
          limit_value: number;
          state: Database["production"]["Enums"]["reading_state"];
          warn_value: number;
        }[];
      };
      record_cooling: {
        Args: { p_args: Json; p_restaurant_id: string; p_station_id: string };
        Returns: Json;
      };
      record_temperature: {
        Args: { p_args: Json; p_restaurant_id: string; p_station_id: string };
        Returns: Json;
      };
      refresh_batch: { Args: { p_batch_id: string }; Returns: undefined };
      register_device: {
        Args: {
          p_name: string;
          p_restaurant_id: string;
          p_station_id: string;
          p_token_hash: string;
        };
        Returns: Json;
      };
      resolve_alert: { Args: { p_alert_id: string; p_resolution: string }; Returns: Json };
      revoke_device: { Args: { p_device_id: string; p_reason: string }; Returns: Json };
      save_checklist_template: {
        Args: { p_items: Json; p_reason: string; p_template_id: string };
        Returns: Json;
      };
      save_kitchen: {
        Args: { p_reason: string; p_restaurant_id: string; p_shifts: Json; p_stations: Json };
        Returns: Json;
      };
      save_push_subscription: {
        Args: { p_auth: string; p_endpoint: string; p_p256dh: string; p_remove?: boolean };
        Returns: Json;
      };
      save_thresholds: {
        Args: { p_changes: Json; p_reason: string; p_restaurant_id: string };
        Returns: Json;
      };
      set_checklist_item: {
        Args: { p_enabled: boolean; p_item_key: string; p_reason: string; p_restaurant_id: string };
        Returns: Json;
      };
      set_my_pin: { Args: { p_pin_hash: string }; Returns: Json };
      start_batch: {
        Args: { p_args: Json; p_restaurant_id: string; p_station_id: string };
        Returns: Json;
      };
      start_checklist: {
        Args: { p_args: Json; p_restaurant_id: string; p_station_id: string; p_user_id: string };
        Returns: Json;
      };
      thresholds: {
        Args: { p_restaurant_id: string };
        Returns: {
          changed_at: string;
          direction: Database["production"]["Enums"]["limit_direction"];
          is_default: boolean;
          limit_value: number;
          parameter: Database["production"]["Enums"]["parameter"];
          pending_validation: boolean;
          unit: string;
          warn_value: number;
        }[];
      };
      thresholds_internal: {
        Args: { p_restaurant_id: string };
        Returns: {
          changed_at: string;
          direction: Database["production"]["Enums"]["limit_direction"];
          is_default: boolean;
          limit_value: number;
          parameter: Database["production"]["Enums"]["parameter"];
          pending_validation: boolean;
          unit: string;
          warn_value: number;
        }[];
      };
      writable_run: {
        Args: {
          p_restaurant_id: string;
          p_run_id: string;
          p_station_id: string;
          p_user_id: string;
        };
        Returns: {
          closed_at: string | null;
          closed_by: string | null;
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          group_id: string;
          id: string;
          kind: Database["production"]["Enums"]["checklist_kind"];
          kitchen_day: string;
          restaurant_id: string;
          shift_id: string;
          station_id: string | null;
          template_id: string;
          updated_at: string;
          updated_by: string | null;
        };
        SetofOptions: {
          from: "*";
          to: "checklist_runs";
          isOneToOne: true;
          isSetofReturn: false;
        };
      };
    };
    Enums: {
      alert_kind:
        | "temperature"
        | "checklist_fail"
        | "cooling"
        | "overdue_reading"
        | "incomplete_checklist"
        | "batch_discarded"
        | "pending_batches";
      answer_result: "ok" | "fail" | "na";
      batch_status: "in_progress" | "complete" | "labeled" | "discarded";
      checklist_kind: "opening_general" | "opening_station" | "closing";
      cooling_stage: "start" | "stage1" | "stage2";
      discard_reason: "temperature" | "cooling" | "expired" | "accident" | "quality" | "other";
      limit_direction: "min" | "max" | "exact";
      parameter:
        | "poultry_core"
        | "ground_meat_core"
        | "pork_core"
        | "fish_core"
        | "egg_core"
        | "filling_core"
        | "hot_holding"
        | "fridge"
        | "freezer"
        | "reheating"
        | "cooling_start"
        | "cooling_stage1"
        | "cooling_stage2"
        | "cooling_stage1_hours"
        | "cooling_stage2_hours"
        | "cooling_reminder";
      reading_kind: "cooking" | "hot_holding" | "fridge" | "freezer" | "reheating";
      reading_state: "ok" | "warn" | "critical" | "no_limit";
    };
    CompositeTypes: {
      [_ in never]: never;
    };
  };
  public: {
    Tables: {
      [_ in never]: never;
    };
    Views: {
      [_ in never]: never;
    };
    Functions: {
      [_ in never]: never;
    };
    Enums: {
      [_ in never]: never;
    };
    CompositeTypes: {
      [_ in never]: never;
    };
  };
  purchasing: {
    Tables: {
      article_aliases: {
        Row: {
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          group_id: string;
          id: string;
          normalized_name: string;
          purchase_product_id: string;
          raw_name: string;
          supplier_id: string;
          supplier_sku: string | null;
          updated_at: string;
          updated_by: string | null;
        };
        ComputedFields: never;
        Insert: {
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id: string;
          id?: string;
          normalized_name?: never;
          purchase_product_id: string;
          raw_name: string;
          supplier_id: string;
          supplier_sku?: string | null;
          updated_at?: string;
          updated_by?: string | null;
        };
        Update: {
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id?: string;
          id?: string;
          normalized_name?: never;
          purchase_product_id?: string;
          raw_name?: string;
          supplier_id?: string;
          supplier_sku?: string | null;
          updated_at?: string;
          updated_by?: string | null;
        };
        Relationships: [];
      };
      attachments: {
        Row: {
          created_at: string;
          created_by: string | null;
          doc_kind: Database["purchasing"]["Enums"]["doc_kind"];
          group_id: string;
          id: string;
          page: number;
          source_id: string;
          source_table: string;
          storage_path: string;
        };
        ComputedFields: never;
        Insert: {
          created_at?: string;
          created_by?: string | null;
          doc_kind: Database["purchasing"]["Enums"]["doc_kind"];
          group_id: string;
          id?: string;
          page?: number;
          source_id: string;
          source_table: string;
          storage_path: string;
        };
        Update: {
          created_at?: string;
          created_by?: string | null;
          doc_kind?: Database["purchasing"]["Enums"]["doc_kind"];
          group_id?: string;
          id?: string;
          page?: number;
          source_id?: string;
          source_table?: string;
          storage_path?: string;
        };
        Relationships: [];
      };
      credit_debit_notes: {
        Row: {
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          group_id: string;
          id: string;
          invoice_id: string;
          issued_on: string;
          net_amount: number;
          note_kind: Database["purchasing"]["Enums"]["note_kind"];
          number: string | null;
          reason: string;
          total_amount: number;
          updated_at: string;
          updated_by: string | null;
        };
        ComputedFields: never;
        Insert: {
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id: string;
          id?: string;
          invoice_id: string;
          issued_on: string;
          net_amount: number;
          note_kind: Database["purchasing"]["Enums"]["note_kind"];
          number?: string | null;
          reason: string;
          total_amount: number;
          updated_at?: string;
          updated_by?: string | null;
        };
        Update: {
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id?: string;
          id?: string;
          invoice_id?: string;
          issued_on?: string;
          net_amount?: number;
          note_kind?: Database["purchasing"]["Enums"]["note_kind"];
          number?: string | null;
          reason?: string;
          total_amount?: number;
          updated_at?: string;
          updated_by?: string | null;
        };
        Relationships: [
          {
            foreignKeyName: "credit_debit_notes_invoice_fkey";
            columns: ["invoice_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "invoices";
            referencedColumns: ["id", "group_id"];
          },
        ];
      };
      invoice_checks: {
        Row: {
          actual_amount: number | null;
          check_kind: Database["purchasing"]["Enums"]["invoice_check_kind"];
          created_at: string;
          created_by: string | null;
          entry_number: number;
          expected_amount: number | null;
          explanation: string;
          group_id: string;
          id: string;
          invoice_id: string;
          invoice_line_id: string | null;
          passed: boolean;
          run_at: string;
          run_id: string;
        };
        ComputedFields: never;
        Insert: {
          actual_amount?: number | null;
          check_kind: Database["purchasing"]["Enums"]["invoice_check_kind"];
          created_at?: string;
          created_by?: string | null;
          entry_number?: never;
          expected_amount?: number | null;
          explanation: string;
          group_id: string;
          id?: string;
          invoice_id: string;
          invoice_line_id?: string | null;
          passed: boolean;
          run_at?: string;
          run_id: string;
        };
        Update: {
          actual_amount?: number | null;
          check_kind?: Database["purchasing"]["Enums"]["invoice_check_kind"];
          created_at?: string;
          created_by?: string | null;
          entry_number?: never;
          expected_amount?: number | null;
          explanation?: string;
          group_id?: string;
          id?: string;
          invoice_id?: string;
          invoice_line_id?: string | null;
          passed?: boolean;
          run_at?: string;
          run_id?: string;
        };
        Relationships: [
          {
            foreignKeyName: "invoice_checks_invoice_fkey";
            columns: ["invoice_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "invoices";
            referencedColumns: ["id", "group_id"];
          },
          {
            foreignKeyName: "invoice_checks_invoice_line_id_fkey";
            columns: ["invoice_line_id"];
            isOneToOne: false;
            referencedRelation: "invoice_lines";
            referencedColumns: ["id"];
          },
        ];
      };
      invoice_lines: {
        Row: {
          billed_quantity: number;
          bonus_per_unit_amount: number;
          bonus1_pct: number;
          bonus2_pct: number;
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          group_id: string;
          id: string;
          internal_tax_amount: number;
          invoice_id: string;
          is_exempt: boolean;
          line_amount: number;
          line_class: Database["purchasing"]["Enums"]["invoice_line_class"];
          line_order: number;
          list_price: number | null;
          purchase_order_line_id: string | null;
          purchase_product_id: string | null;
          raw_name: string;
          supplier_sku: string | null;
          unit_price: number;
          units: number | null;
          unmapped_article_id: string | null;
          updated_at: string;
          updated_by: string | null;
          vat_rate: number | null;
        };
        ComputedFields: never;
        Insert: {
          billed_quantity: number;
          bonus_per_unit_amount?: number;
          bonus1_pct?: number;
          bonus2_pct?: number;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id: string;
          id?: string;
          internal_tax_amount?: number;
          invoice_id: string;
          is_exempt?: boolean;
          line_amount: number;
          line_class?: Database["purchasing"]["Enums"]["invoice_line_class"];
          line_order: number;
          list_price?: number | null;
          purchase_order_line_id?: string | null;
          purchase_product_id?: string | null;
          raw_name: string;
          supplier_sku?: string | null;
          unit_price: number;
          units?: number | null;
          unmapped_article_id?: string | null;
          updated_at?: string;
          updated_by?: string | null;
          vat_rate?: number | null;
        };
        Update: {
          billed_quantity?: number;
          bonus_per_unit_amount?: number;
          bonus1_pct?: number;
          bonus2_pct?: number;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id?: string;
          id?: string;
          internal_tax_amount?: number;
          invoice_id?: string;
          is_exempt?: boolean;
          line_amount?: number;
          line_class?: Database["purchasing"]["Enums"]["invoice_line_class"];
          line_order?: number;
          list_price?: number | null;
          purchase_order_line_id?: string | null;
          purchase_product_id?: string | null;
          raw_name?: string;
          supplier_sku?: string | null;
          unit_price?: number;
          units?: number | null;
          unmapped_article_id?: string | null;
          updated_at?: string;
          updated_by?: string | null;
          vat_rate?: number | null;
        };
        Relationships: [
          {
            foreignKeyName: "invoice_lines_invoice_fkey";
            columns: ["invoice_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "invoices";
            referencedColumns: ["id", "group_id"];
          },
          {
            foreignKeyName: "invoice_lines_purchase_order_line_id_fkey";
            columns: ["purchase_order_line_id"];
            isOneToOne: false;
            referencedRelation: "purchase_order_lines";
            referencedColumns: ["id"];
          },
          {
            foreignKeyName: "invoice_lines_unmapped_fkey";
            columns: ["unmapped_article_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "unmapped_articles";
            referencedColumns: ["id", "group_id"];
          },
        ];
      };
      invoice_orders: {
        Row: {
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          group_id: string;
          id: string;
          invoice_id: string;
          purchase_order_id: string;
          updated_at: string;
          updated_by: string | null;
        };
        ComputedFields: never;
        Insert: {
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id: string;
          id?: string;
          invoice_id: string;
          purchase_order_id: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Update: {
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id?: string;
          id?: string;
          invoice_id?: string;
          purchase_order_id?: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Relationships: [
          {
            foreignKeyName: "invoice_orders_invoice_fkey";
            columns: ["invoice_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "invoices";
            referencedColumns: ["id", "group_id"];
          },
          {
            foreignKeyName: "invoice_orders_order_fkey";
            columns: ["purchase_order_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "purchase_orders";
            referencedColumns: ["id", "group_id"];
          },
        ];
      };
      invoice_taxes: {
        Row: {
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          group_id: string;
          id: string;
          invoice_id: string;
          jurisdiction: string | null;
          rate_pct: number | null;
          regime: string | null;
          tax_amount: number;
          tax_kind: Database["purchasing"]["Enums"]["invoice_tax_kind"];
          updated_at: string;
          updated_by: string | null;
        };
        ComputedFields: never;
        Insert: {
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id: string;
          id?: string;
          invoice_id: string;
          jurisdiction?: string | null;
          rate_pct?: number | null;
          regime?: string | null;
          tax_amount: number;
          tax_kind: Database["purchasing"]["Enums"]["invoice_tax_kind"];
          updated_at?: string;
          updated_by?: string | null;
        };
        Update: {
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id?: string;
          id?: string;
          invoice_id?: string;
          jurisdiction?: string | null;
          rate_pct?: number | null;
          regime?: string | null;
          tax_amount?: number;
          tax_kind?: Database["purchasing"]["Enums"]["invoice_tax_kind"];
          updated_at?: string;
          updated_by?: string | null;
        };
        Relationships: [
          {
            foreignKeyName: "invoice_taxes_invoice_fkey";
            columns: ["invoice_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "invoices";
            referencedColumns: ["id", "group_id"];
          },
        ];
      };
      invoices: {
        Row: {
          approved_at: string | null;
          approved_by: string | null;
          authorization_code: string | null;
          authorization_expires_on: string | null;
          authorization_kind: Database["purchasing"]["Enums"]["authorization_kind"] | null;
          brand_id: string;
          cancelled_reason: string | null;
          created_at: string;
          created_by: string | null;
          currency: string;
          deleted_at: string | null;
          deleted_by: string | null;
          discount_amount: number;
          due_on: string;
          due_on_source: Database["purchasing"]["Enums"]["due_on_source"];
          edited_by: string[];
          exempt_amount: number;
          group_id: string;
          id: string;
          internal_tax_amount: number;
          invoice_class: Database["purchasing"]["Enums"]["invoice_class"];
          issued_on: string;
          issuer_tax_id: string | null;
          legal_entity_id: string | null;
          legal_entity_tax_id: string | null;
          loaded_by: string;
          net_amount: number;
          notes: string | null;
          number: number;
          observed_reason: string | null;
          perception_amount: number;
          point_of_sale: number | null;
          receiver_tax_id: string | null;
          remito_refs: string | null;
          restaurant_id: string;
          rounding_amount: number;
          status: Database["purchasing"]["Enums"]["invoice_status"];
          supplier_balance_amount: number | null;
          supplier_id: string;
          supplier_order_ref: string | null;
          total_amount: number;
          updated_at: string;
          updated_by: string | null;
          vat_amount: number;
        };
        ComputedFields: never;
        Insert: {
          approved_at?: string | null;
          approved_by?: string | null;
          authorization_code?: string | null;
          authorization_expires_on?: string | null;
          authorization_kind?: Database["purchasing"]["Enums"]["authorization_kind"] | null;
          brand_id: string;
          cancelled_reason?: string | null;
          created_at?: string;
          created_by?: string | null;
          currency?: string;
          deleted_at?: string | null;
          deleted_by?: string | null;
          discount_amount?: number;
          due_on: string;
          due_on_source: Database["purchasing"]["Enums"]["due_on_source"];
          edited_by?: string[];
          exempt_amount?: number;
          group_id: string;
          id?: string;
          internal_tax_amount?: number;
          invoice_class: Database["purchasing"]["Enums"]["invoice_class"];
          issued_on: string;
          issuer_tax_id?: string | null;
          legal_entity_id?: string | null;
          legal_entity_tax_id?: string | null;
          loaded_by: string;
          net_amount?: number;
          notes?: string | null;
          number: number;
          observed_reason?: string | null;
          perception_amount?: number;
          point_of_sale?: number | null;
          receiver_tax_id?: string | null;
          remito_refs?: string | null;
          restaurant_id: string;
          rounding_amount?: number;
          status?: Database["purchasing"]["Enums"]["invoice_status"];
          supplier_balance_amount?: number | null;
          supplier_id: string;
          supplier_order_ref?: string | null;
          total_amount?: number;
          updated_at?: string;
          updated_by?: string | null;
          vat_amount?: number;
        };
        Update: {
          approved_at?: string | null;
          approved_by?: string | null;
          authorization_code?: string | null;
          authorization_expires_on?: string | null;
          authorization_kind?: Database["purchasing"]["Enums"]["authorization_kind"] | null;
          brand_id?: string;
          cancelled_reason?: string | null;
          created_at?: string;
          created_by?: string | null;
          currency?: string;
          deleted_at?: string | null;
          deleted_by?: string | null;
          discount_amount?: number;
          due_on?: string;
          due_on_source?: Database["purchasing"]["Enums"]["due_on_source"];
          edited_by?: string[];
          exempt_amount?: number;
          group_id?: string;
          id?: string;
          internal_tax_amount?: number;
          invoice_class?: Database["purchasing"]["Enums"]["invoice_class"];
          issued_on?: string;
          issuer_tax_id?: string | null;
          legal_entity_id?: string | null;
          legal_entity_tax_id?: string | null;
          loaded_by?: string;
          net_amount?: number;
          notes?: string | null;
          number?: number;
          observed_reason?: string | null;
          perception_amount?: number;
          point_of_sale?: number | null;
          receiver_tax_id?: string | null;
          remito_refs?: string | null;
          restaurant_id?: string;
          rounding_amount?: number;
          status?: Database["purchasing"]["Enums"]["invoice_status"];
          supplier_balance_amount?: number | null;
          supplier_id?: string;
          supplier_order_ref?: string | null;
          total_amount?: number;
          updated_at?: string;
          updated_by?: string | null;
          vat_amount?: number;
        };
        Relationships: [];
      };
      outbound_messages: {
        Row: {
          attempts: number;
          body: string;
          channel: Database["purchasing"]["Enums"]["channel"];
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          group_id: string;
          id: string;
          last_error: string | null;
          next_attempt_at: string;
          sent_at: string | null;
          source_id: string;
          source_table: string;
          status: Database["purchasing"]["Enums"]["message_status"];
          subject: string;
          target: string;
          updated_at: string;
          updated_by: string | null;
        };
        ComputedFields: never;
        Insert: {
          attempts?: number;
          body: string;
          channel: Database["purchasing"]["Enums"]["channel"];
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id: string;
          id?: string;
          last_error?: string | null;
          next_attempt_at?: string;
          sent_at?: string | null;
          source_id: string;
          source_table: string;
          status?: Database["purchasing"]["Enums"]["message_status"];
          subject: string;
          target: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Update: {
          attempts?: number;
          body?: string;
          channel?: Database["purchasing"]["Enums"]["channel"];
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id?: string;
          id?: string;
          last_error?: string | null;
          next_attempt_at?: string;
          sent_at?: string | null;
          source_id?: string;
          source_table?: string;
          status?: Database["purchasing"]["Enums"]["message_status"];
          subject?: string;
          target?: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Relationships: [];
      };
      payment_allocations: {
        Row: {
          allocated_amount: number;
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          group_id: string;
          id: string;
          invoice_id: string;
          payment_id: string;
          updated_at: string;
          updated_by: string | null;
        };
        ComputedFields: never;
        Insert: {
          allocated_amount: number;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id: string;
          id?: string;
          invoice_id: string;
          payment_id: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Update: {
          allocated_amount?: number;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id?: string;
          id?: string;
          invoice_id?: string;
          payment_id?: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Relationships: [
          {
            foreignKeyName: "payment_allocations_invoice_fkey";
            columns: ["invoice_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "invoices";
            referencedColumns: ["id", "group_id"];
          },
          {
            foreignKeyName: "payment_allocations_payment_fkey";
            columns: ["payment_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "payments";
            referencedColumns: ["id", "group_id"];
          },
        ];
      };
      payment_orders: {
        Row: {
          brand_id: string;
          created_at: string;
          created_by: string | null;
          currency: string;
          deleted_at: string | null;
          deleted_by: string | null;
          group_id: string;
          id: string;
          legal_entity_id: string;
          notes: string | null;
          number: string;
          paid_on: string;
          restaurant_id: string;
          status: Database["purchasing"]["Enums"]["payment_order_status"];
          supplier_id: string;
          total_amount: number;
          updated_at: string;
          updated_by: string | null;
          version: number;
          voided_at: string | null;
          voided_by: string | null;
          voided_reason: string | null;
          withholding_gross_income: number;
          withholding_income_tax: number;
          withholding_vat: number;
        };
        ComputedFields: never;
        Insert: {
          brand_id: string;
          created_at?: string;
          created_by?: string | null;
          currency?: string;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id: string;
          id?: string;
          legal_entity_id: string;
          notes?: string | null;
          number: string;
          paid_on: string;
          restaurant_id: string;
          status?: Database["purchasing"]["Enums"]["payment_order_status"];
          supplier_id: string;
          total_amount: number;
          updated_at?: string;
          updated_by?: string | null;
          version?: number;
          voided_at?: string | null;
          voided_by?: string | null;
          voided_reason?: string | null;
          withholding_gross_income?: number;
          withholding_income_tax?: number;
          withholding_vat?: number;
        };
        Update: {
          brand_id?: string;
          created_at?: string;
          created_by?: string | null;
          currency?: string;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id?: string;
          id?: string;
          legal_entity_id?: string;
          notes?: string | null;
          number?: string;
          paid_on?: string;
          restaurant_id?: string;
          status?: Database["purchasing"]["Enums"]["payment_order_status"];
          supplier_id?: string;
          total_amount?: number;
          updated_at?: string;
          updated_by?: string | null;
          version?: number;
          voided_at?: string | null;
          voided_by?: string | null;
          voided_reason?: string | null;
          withholding_gross_income?: number;
          withholding_income_tax?: number;
          withholding_vat?: number;
        };
        Relationships: [];
      };
      payments: {
        Row: {
          brand_id: string;
          check_bank: string | null;
          check_drawer_name: string | null;
          check_drawer_tax_id: string | null;
          check_due_on: string | null;
          check_number: string | null;
          check_third_party: boolean;
          company_account_id: string | null;
          created_at: string;
          created_by: string | null;
          currency: string;
          deleted_at: string | null;
          deleted_by: string | null;
          group_id: string;
          id: string;
          method: Database["purchasing"]["Enums"]["payment_method"];
          notes: string | null;
          paid_on: string;
          payment_account_id: string | null;
          payment_amount: number;
          payment_order_id: string | null;
          receipt_id: string | null;
          reference: string | null;
          restaurant_id: string;
          status: Database["purchasing"]["Enums"]["payment_status"];
          supplier_id: string;
          updated_at: string;
          updated_by: string | null;
          voided_at: string | null;
          voided_by: string | null;
          voided_reason: string | null;
          withholding_amount: number | null;
        };
        ComputedFields: never;
        Insert: {
          brand_id: string;
          check_bank?: string | null;
          check_drawer_name?: string | null;
          check_drawer_tax_id?: string | null;
          check_due_on?: string | null;
          check_number?: string | null;
          check_third_party?: boolean;
          company_account_id?: string | null;
          created_at?: string;
          created_by?: string | null;
          currency?: string;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id: string;
          id?: string;
          method: Database["purchasing"]["Enums"]["payment_method"];
          notes?: string | null;
          paid_on: string;
          payment_account_id?: string | null;
          payment_amount: number;
          payment_order_id?: string | null;
          receipt_id?: string | null;
          reference?: string | null;
          restaurant_id: string;
          status?: Database["purchasing"]["Enums"]["payment_status"];
          supplier_id: string;
          updated_at?: string;
          updated_by?: string | null;
          voided_at?: string | null;
          voided_by?: string | null;
          voided_reason?: string | null;
          withholding_amount?: number | null;
        };
        Update: {
          brand_id?: string;
          check_bank?: string | null;
          check_drawer_name?: string | null;
          check_drawer_tax_id?: string | null;
          check_due_on?: string | null;
          check_number?: string | null;
          check_third_party?: boolean;
          company_account_id?: string | null;
          created_at?: string;
          created_by?: string | null;
          currency?: string;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id?: string;
          id?: string;
          method?: Database["purchasing"]["Enums"]["payment_method"];
          notes?: string | null;
          paid_on?: string;
          payment_account_id?: string | null;
          payment_amount?: number;
          payment_order_id?: string | null;
          receipt_id?: string | null;
          reference?: string | null;
          restaurant_id?: string;
          status?: Database["purchasing"]["Enums"]["payment_status"];
          supplier_id?: string;
          updated_at?: string;
          updated_by?: string | null;
          voided_at?: string | null;
          voided_by?: string | null;
          voided_reason?: string | null;
          withholding_amount?: number | null;
        };
        Relationships: [
          {
            foreignKeyName: "payments_order_fkey";
            columns: ["payment_order_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "payment_orders";
            referencedColumns: ["id", "group_id"];
          },
          {
            foreignKeyName: "payments_payment_account_id_fkey";
            columns: ["payment_account_id"];
            isOneToOne: false;
            referencedRelation: "supplier_payment_accounts";
            referencedColumns: ["id"];
          },
          {
            foreignKeyName: "payments_receipt_id_fkey";
            columns: ["receipt_id"];
            isOneToOne: false;
            referencedRelation: "receipts";
            referencedColumns: ["id"];
          },
        ];
      };
      price_list_items: {
        Row: {
          bonus_per_unit_amount: number;
          bonus1_pct: number;
          bonus2_pct: number;
          created_at: string;
          created_by: string | null;
          currency: string;
          deleted_at: string | null;
          deleted_by: string | null;
          group_id: string;
          id: string;
          includes_vat: boolean;
          line_order: number;
          list_price: number;
          price_list_id: string;
          purchase_product_id: string | null;
          raw_name: string;
          supplier_sku: string | null;
          unmapped_article_id: string | null;
          updated_at: string;
          updated_by: string | null;
          vat_rate: number;
        };
        ComputedFields: never;
        Insert: {
          bonus_per_unit_amount?: number;
          bonus1_pct?: number;
          bonus2_pct?: number;
          created_at?: string;
          created_by?: string | null;
          currency?: string;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id: string;
          id?: string;
          includes_vat?: boolean;
          line_order: number;
          list_price: number;
          price_list_id: string;
          purchase_product_id?: string | null;
          raw_name: string;
          supplier_sku?: string | null;
          unmapped_article_id?: string | null;
          updated_at?: string;
          updated_by?: string | null;
          vat_rate: number;
        };
        Update: {
          bonus_per_unit_amount?: number;
          bonus1_pct?: number;
          bonus2_pct?: number;
          created_at?: string;
          created_by?: string | null;
          currency?: string;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id?: string;
          id?: string;
          includes_vat?: boolean;
          line_order?: number;
          list_price?: number;
          price_list_id?: string;
          purchase_product_id?: string | null;
          raw_name?: string;
          supplier_sku?: string | null;
          unmapped_article_id?: string | null;
          updated_at?: string;
          updated_by?: string | null;
          vat_rate?: number;
        };
        Relationships: [
          {
            foreignKeyName: "price_list_items_list_fkey";
            columns: ["price_list_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "price_lists";
            referencedColumns: ["id", "group_id"];
          },
          {
            foreignKeyName: "price_list_items_unmapped_fkey";
            columns: ["unmapped_article_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "unmapped_articles";
            referencedColumns: ["id", "group_id"];
          },
        ];
      };
      price_lists: {
        Row: {
          accepted_at: string | null;
          accepted_by: string | null;
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          expired_notified_at: string | null;
          group_id: string;
          id: string;
          notes: string | null;
          previous_version_id: string | null;
          received_on: string;
          status: Database["purchasing"]["Enums"]["price_list_status"];
          supplier_id: string;
          updated_at: string;
          updated_by: string | null;
          valid_from: string;
          version: number;
          voided_at: string | null;
          voided_by: string | null;
          voided_reason: string | null;
        };
        ComputedFields: never;
        Insert: {
          accepted_at?: string | null;
          accepted_by?: string | null;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          expired_notified_at?: string | null;
          group_id: string;
          id?: string;
          notes?: string | null;
          previous_version_id?: string | null;
          received_on: string;
          status?: Database["purchasing"]["Enums"]["price_list_status"];
          supplier_id: string;
          updated_at?: string;
          updated_by?: string | null;
          valid_from: string;
          version?: number;
          voided_at?: string | null;
          voided_by?: string | null;
          voided_reason?: string | null;
        };
        Update: {
          accepted_at?: string | null;
          accepted_by?: string | null;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          expired_notified_at?: string | null;
          group_id?: string;
          id?: string;
          notes?: string | null;
          previous_version_id?: string | null;
          received_on?: string;
          status?: Database["purchasing"]["Enums"]["price_list_status"];
          supplier_id?: string;
          updated_at?: string;
          updated_by?: string | null;
          valid_from?: string;
          version?: number;
          voided_at?: string | null;
          voided_by?: string | null;
          voided_reason?: string | null;
        };
        Relationships: [
          {
            foreignKeyName: "price_lists_previous_fkey";
            columns: ["previous_version_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "price_lists";
            referencedColumns: ["id", "group_id"];
          },
        ];
      };
      purchase_order_events: {
        Row: {
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          group_id: string;
          id: string;
          kind: Database["purchasing"]["Enums"]["po_event_kind"];
          message: string;
          purchase_order_id: string;
          updated_at: string;
          updated_by: string | null;
        };
        ComputedFields: never;
        Insert: {
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id: string;
          id?: string;
          kind: Database["purchasing"]["Enums"]["po_event_kind"];
          message: string;
          purchase_order_id: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Update: {
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id?: string;
          id?: string;
          kind?: Database["purchasing"]["Enums"]["po_event_kind"];
          message?: string;
          purchase_order_id?: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Relationships: [
          {
            foreignKeyName: "purchase_order_events_order_fkey";
            columns: ["purchase_order_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "purchase_orders";
            referencedColumns: ["id", "group_id"];
          },
        ];
      };
      purchase_order_lines: {
        Row: {
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          group_id: string;
          id: string;
          ingredient_id: string | null;
          line_note: string | null;
          line_order: number;
          price_list_item_id: string | null;
          purchase_order_id: string;
          purchase_product_id: string | null;
          quantity: number;
          received_quantity: number;
          unit_id: string | null;
          unit_price: number | null;
          updated_at: string;
          updated_by: string | null;
        };
        ComputedFields: never;
        Insert: {
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id: string;
          id?: string;
          ingredient_id?: string | null;
          line_note?: string | null;
          line_order: number;
          price_list_item_id?: string | null;
          purchase_order_id: string;
          purchase_product_id?: string | null;
          quantity: number;
          received_quantity?: number;
          unit_id?: string | null;
          unit_price?: number | null;
          updated_at?: string;
          updated_by?: string | null;
        };
        Update: {
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id?: string;
          id?: string;
          ingredient_id?: string | null;
          line_note?: string | null;
          line_order?: number;
          price_list_item_id?: string | null;
          purchase_order_id?: string;
          purchase_product_id?: string | null;
          quantity?: number;
          received_quantity?: number;
          unit_id?: string | null;
          unit_price?: number | null;
          updated_at?: string;
          updated_by?: string | null;
        };
        Relationships: [
          {
            foreignKeyName: "purchase_order_lines_order_fkey";
            columns: ["purchase_order_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "purchase_orders";
            referencedColumns: ["id", "group_id"];
          },
          {
            foreignKeyName: "purchase_order_lines_price_item_fkey";
            columns: ["price_list_item_id"];
            isOneToOne: false;
            referencedRelation: "price_list_items";
            referencedColumns: ["id"];
          },
        ];
      };
      purchase_orders: {
        Row: {
          approval_request_id: string | null;
          brand_id: string;
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          expected_delivery_on: string;
          group_id: string;
          id: string;
          notes: string | null;
          number: string;
          requested_by: string;
          restaurant_id: string;
          sent_at: string | null;
          sent_channel: Database["purchasing"]["Enums"]["channel"] | null;
          status: Database["purchasing"]["Enums"]["po_status"];
          supplier_id: string;
          updated_at: string;
          updated_by: string | null;
        };
        ComputedFields: never;
        Insert: {
          approval_request_id?: string | null;
          brand_id: string;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          expected_delivery_on: string;
          group_id: string;
          id?: string;
          notes?: string | null;
          number: string;
          requested_by: string;
          restaurant_id: string;
          sent_at?: string | null;
          sent_channel?: Database["purchasing"]["Enums"]["channel"] | null;
          status?: Database["purchasing"]["Enums"]["po_status"];
          supplier_id: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Update: {
          approval_request_id?: string | null;
          brand_id?: string;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          expected_delivery_on?: string;
          group_id?: string;
          id?: string;
          notes?: string | null;
          number?: string;
          requested_by?: string;
          restaurant_id?: string;
          sent_at?: string | null;
          sent_channel?: Database["purchasing"]["Enums"]["channel"] | null;
          status?: Database["purchasing"]["Enums"]["po_status"];
          supplier_id?: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Relationships: [];
      };
      receipt_lines: {
        Row: {
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          description: string | null;
          group_id: string;
          id: string;
          ingredient_id: string | null;
          issue: Database["purchasing"]["Enums"]["receipt_issue"] | null;
          line_order: number;
          lot_code: string | null;
          note: string | null;
          ok: boolean;
          purchase_order_line_id: string | null;
          purchase_product_id: string | null;
          receipt_id: string;
          received_quantity: number;
          received_weight: number | null;
          unmapped_article_id: string | null;
          updated_at: string;
          updated_by: string | null;
        };
        ComputedFields: never;
        Insert: {
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          description?: string | null;
          group_id: string;
          id?: string;
          ingredient_id?: string | null;
          issue?: Database["purchasing"]["Enums"]["receipt_issue"] | null;
          line_order: number;
          lot_code?: string | null;
          note?: string | null;
          ok: boolean;
          purchase_order_line_id?: string | null;
          purchase_product_id?: string | null;
          receipt_id: string;
          received_quantity: number;
          received_weight?: number | null;
          unmapped_article_id?: string | null;
          updated_at?: string;
          updated_by?: string | null;
        };
        Update: {
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          description?: string | null;
          group_id?: string;
          id?: string;
          ingredient_id?: string | null;
          issue?: Database["purchasing"]["Enums"]["receipt_issue"] | null;
          line_order?: number;
          lot_code?: string | null;
          note?: string | null;
          ok?: boolean;
          purchase_order_line_id?: string | null;
          purchase_product_id?: string | null;
          receipt_id?: string;
          received_quantity?: number;
          received_weight?: number | null;
          unmapped_article_id?: string | null;
          updated_at?: string;
          updated_by?: string | null;
        };
        Relationships: [
          {
            foreignKeyName: "receipt_lines_purchase_order_line_id_fkey";
            columns: ["purchase_order_line_id"];
            isOneToOne: false;
            referencedRelation: "purchase_order_lines";
            referencedColumns: ["id"];
          },
          {
            foreignKeyName: "receipt_lines_receipt_fkey";
            columns: ["receipt_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "receipts";
            referencedColumns: ["id", "group_id"];
          },
          {
            foreignKeyName: "receipt_lines_unmapped_fkey";
            columns: ["unmapped_article_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "unmapped_articles";
            referencedColumns: ["id", "group_id"];
          },
        ];
      };
      receipts: {
        Row: {
          brand_id: string;
          cash_paid_amount: number | null;
          closed_at: string | null;
          closed_by: string | null;
          created_at: string;
          created_by: string | null;
          currency: string;
          deleted_at: string | null;
          deleted_by: string | null;
          group_id: string;
          id: string;
          paper_kind: Database["purchasing"]["Enums"]["paper_kind"] | null;
          paper_number: string | null;
          purchase_order_id: string | null;
          received_by: string;
          restaurant_id: string;
          result: Database["purchasing"]["Enums"]["receipt_result"] | null;
          status: Database["purchasing"]["Enums"]["receipt_status"];
          supplier_id: string;
          updated_at: string;
          updated_by: string | null;
        };
        ComputedFields: never;
        Insert: {
          brand_id: string;
          cash_paid_amount?: number | null;
          closed_at?: string | null;
          closed_by?: string | null;
          created_at?: string;
          created_by?: string | null;
          currency?: string;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id: string;
          id?: string;
          paper_kind?: Database["purchasing"]["Enums"]["paper_kind"] | null;
          paper_number?: string | null;
          purchase_order_id?: string | null;
          received_by: string;
          restaurant_id: string;
          result?: Database["purchasing"]["Enums"]["receipt_result"] | null;
          status?: Database["purchasing"]["Enums"]["receipt_status"];
          supplier_id: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Update: {
          brand_id?: string;
          cash_paid_amount?: number | null;
          closed_at?: string | null;
          closed_by?: string | null;
          created_at?: string;
          created_by?: string | null;
          currency?: string;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id?: string;
          id?: string;
          paper_kind?: Database["purchasing"]["Enums"]["paper_kind"] | null;
          paper_number?: string | null;
          purchase_order_id?: string | null;
          received_by?: string;
          restaurant_id?: string;
          result?: Database["purchasing"]["Enums"]["receipt_result"] | null;
          status?: Database["purchasing"]["Enums"]["receipt_status"];
          supplier_id?: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Relationships: [
          {
            foreignKeyName: "receipts_order_fkey";
            columns: ["purchase_order_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "purchase_orders";
            referencedColumns: ["id", "group_id"];
          },
        ];
      };
      supplier_categories: {
        Row: {
          category_id: string;
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          group_id: string;
          id: string;
          supplier_id: string;
          updated_at: string;
          updated_by: string | null;
        };
        ComputedFields: never;
        Insert: {
          category_id: string;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id: string;
          id?: string;
          supplier_id: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Update: {
          category_id?: string;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id?: string;
          id?: string;
          supplier_id?: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Relationships: [];
      };
      supplier_customer_numbers: {
        Row: {
          created_at: string;
          created_by: string | null;
          customer_number: string;
          deleted_at: string | null;
          deleted_by: string | null;
          group_id: string;
          id: string;
          restaurant_id: string;
          supplier_id: string;
          updated_at: string;
          updated_by: string | null;
        };
        ComputedFields: never;
        Insert: {
          created_at?: string;
          created_by?: string | null;
          customer_number: string;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id: string;
          id?: string;
          restaurant_id: string;
          supplier_id: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Update: {
          created_at?: string;
          created_by?: string | null;
          customer_number?: string;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id?: string;
          id?: string;
          restaurant_id?: string;
          supplier_id?: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Relationships: [];
      };
      supplier_payment_accounts: {
        Row: {
          alias: string | null;
          bank: string | null;
          cbu: string | null;
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          electronic_code: string | null;
          group_id: string;
          holder_name: string | null;
          holder_tax_id: string | null;
          id: string;
          is_active: boolean;
          method: Database["purchasing"]["Enums"]["payment_method"];
          supplier_id: string;
          updated_at: string;
          updated_by: string | null;
          account_label: string | null;
        };
        ComputedFields: "account_label";
        Insert: {
          alias?: string | null;
          bank?: string | null;
          cbu?: string | null;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          electronic_code?: string | null;
          group_id: string;
          holder_name?: string | null;
          holder_tax_id?: string | null;
          id?: string;
          is_active?: boolean;
          method: Database["purchasing"]["Enums"]["payment_method"];
          supplier_id: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Update: {
          alias?: string | null;
          bank?: string | null;
          cbu?: string | null;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          electronic_code?: string | null;
          group_id?: string;
          holder_name?: string | null;
          holder_tax_id?: string | null;
          id?: string;
          is_active?: boolean;
          method?: Database["purchasing"]["Enums"]["payment_method"];
          supplier_id?: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Relationships: [];
      };
      supplier_payment_terms: {
        Row: {
          created_at: string;
          created_by: string | null;
          currency: string;
          deleted_at: string | null;
          deleted_by: string | null;
          group_id: string;
          id: string;
          minimum_order_amount: number | null;
          payment_days: number;
          payment_terms: Database["purchasing"]["Enums"]["payment_terms"];
          supplier_id: string;
          updated_at: string;
          updated_by: string | null;
        };
        ComputedFields: never;
        Insert: {
          created_at?: string;
          created_by?: string | null;
          currency?: string;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id: string;
          id?: string;
          minimum_order_amount?: number | null;
          payment_days?: number;
          payment_terms: Database["purchasing"]["Enums"]["payment_terms"];
          supplier_id: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Update: {
          created_at?: string;
          created_by?: string | null;
          currency?: string;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id?: string;
          id?: string;
          minimum_order_amount?: number | null;
          payment_days?: number;
          payment_terms?: Database["purchasing"]["Enums"]["payment_terms"];
          supplier_id?: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Relationships: [];
      };
      supplier_terms: {
        Row: {
          billing_modes: Database["purchasing"]["Enums"]["billing_mode"][];
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          delivery_days: number[];
          group_id: string;
          id: string;
          order_days: number[];
          po_channel: Database["purchasing"]["Enums"]["channel"] | null;
          po_channel_target: string | null;
          price_list_frequency: Database["purchasing"]["Enums"]["list_frequency"] | null;
          receiving_from: string | null;
          receiving_to: string | null;
          requires_po_approval: boolean;
          supplier_id: string;
          updated_at: string;
          updated_by: string | null;
        };
        ComputedFields: never;
        Insert: {
          billing_modes?: Database["purchasing"]["Enums"]["billing_mode"][];
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          delivery_days?: number[];
          group_id: string;
          id?: string;
          order_days?: number[];
          po_channel?: Database["purchasing"]["Enums"]["channel"] | null;
          po_channel_target?: string | null;
          price_list_frequency?: Database["purchasing"]["Enums"]["list_frequency"] | null;
          receiving_from?: string | null;
          receiving_to?: string | null;
          requires_po_approval?: boolean;
          supplier_id: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Update: {
          billing_modes?: Database["purchasing"]["Enums"]["billing_mode"][];
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          delivery_days?: number[];
          group_id?: string;
          id?: string;
          order_days?: number[];
          po_channel?: Database["purchasing"]["Enums"]["channel"] | null;
          po_channel_target?: string | null;
          price_list_frequency?: Database["purchasing"]["Enums"]["list_frequency"] | null;
          receiving_from?: string | null;
          receiving_to?: string | null;
          requires_po_approval?: boolean;
          supplier_id?: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Relationships: [];
      };
      unmapped_articles: {
        Row: {
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          found_in: Database["purchasing"]["Enums"]["article_source"];
          group_id: string;
          id: string;
          normalized_name: string;
          package_hint: string | null;
          purchase_product_id: string | null;
          raw_name: string;
          resolved_at: string | null;
          resolved_by: string | null;
          source_id: string | null;
          status: Database["purchasing"]["Enums"]["unmapped_status"];
          suggested_product_id: string | null;
          supplier_id: string;
          supplier_sku: string | null;
          updated_at: string;
          updated_by: string | null;
        };
        ComputedFields: never;
        Insert: {
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          found_in: Database["purchasing"]["Enums"]["article_source"];
          group_id: string;
          id?: string;
          normalized_name?: never;
          package_hint?: string | null;
          purchase_product_id?: string | null;
          raw_name: string;
          resolved_at?: string | null;
          resolved_by?: string | null;
          source_id?: string | null;
          status?: Database["purchasing"]["Enums"]["unmapped_status"];
          suggested_product_id?: string | null;
          supplier_id: string;
          supplier_sku?: string | null;
          updated_at?: string;
          updated_by?: string | null;
        };
        Update: {
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          found_in?: Database["purchasing"]["Enums"]["article_source"];
          group_id?: string;
          id?: string;
          normalized_name?: never;
          package_hint?: string | null;
          purchase_product_id?: string | null;
          raw_name?: string;
          resolved_at?: string | null;
          resolved_by?: string | null;
          source_id?: string | null;
          status?: Database["purchasing"]["Enums"]["unmapped_status"];
          suggested_product_id?: string | null;
          supplier_id?: string;
          supplier_sku?: string | null;
          updated_at?: string;
          updated_by?: string | null;
        };
        Relationships: [];
      };
    };
    Views: {
      [_ in never]: never;
    };
    Functions: {
      accept_price_list: {
        Args: { p_confirm_review?: boolean; p_id: string; p_reason: string };
        Returns: Json;
      };
      account_label: {
        Args: {
          p_acc: Omit<
            Database["purchasing"]["Tables"]["supplier_payment_accounts"]["Row"],
            Database["purchasing"]["Tables"]["supplier_payment_accounts"]["ComputedFields"]
          >;
        };
        Returns: string;
      };
      add_credit_debit_note: {
        Args: { p_invoice_id: string; p_note: Json; p_reason: string };
        Returns: Json;
      };
      add_invoice_attachment: {
        Args: {
          p_page?: number;
          p_source_id: string;
          p_source_table: string;
          p_storage_path: string;
        };
        Returns: Json;
      };
      add_payment_attachment: {
        Args: { p_page?: number; p_payment_id: string; p_storage_path: string };
        Returns: Json;
      };
      add_price_list_attachment: {
        Args: { p_page: number; p_price_list_id: string; p_reason: string; p_storage_path: string };
        Returns: Json;
      };
      add_price_list_items: {
        Args: {
          p_items: Json;
          p_list: Omit<
            Database["purchasing"]["Tables"]["price_lists"]["Row"],
            Database["purchasing"]["Tables"]["price_lists"]["ComputedFields"]
          >;
        };
        Returns: Json;
      };
      add_receipt_attachment: {
        Args: {
          p_kind: Database["purchasing"]["Enums"]["doc_kind"];
          p_page?: number;
          p_receipt_id: string;
          p_storage_path: string;
        };
        Returns: Json;
      };
      ai_confirm_invoice: {
        Args: { p_corrected_fields: Json; p_proposal_id: string };
        Returns: Json;
      };
      ai_fill_invoice: { Args: { p_invoice_id: string; p_proposal_id: string }; Returns: Json };
      ai_finish_invoice_reading: {
        Args: {
          p_actor_id: string;
          p_cost_usd: number;
          p_duration_ms: number;
          p_error: string;
          p_file_count: number;
          p_input_tokens: number;
          p_model: string;
          p_output_tokens: number;
          p_proposal: Json;
          p_review: Json;
          p_run_id: string;
          p_status: string;
        };
        Returns: Json;
      };
      ai_invoice_reading: { Args: { p_invoice_id: string }; Returns: Json };
      ai_link_invoice: { Args: { p_invoice_id: string; p_proposal_id: string }; Returns: Json };
      ai_start_invoice_reading: { Args: { p_restaurant_id: string }; Returns: Json };
      allocate_payment: {
        Args: { p_amount: number; p_invoice_id: string; p_payment_id: string };
        Returns: undefined;
      };
      apply_invoice_header: {
        Args: {
          p_header: Json;
          p_inv: Omit<
            Database["purchasing"]["Tables"]["invoices"]["Row"],
            Database["purchasing"]["Tables"]["invoices"]["ComputedFields"]
          >;
        };
        Returns: {
          approved_at: string | null;
          approved_by: string | null;
          authorization_code: string | null;
          authorization_expires_on: string | null;
          authorization_kind: Database["purchasing"]["Enums"]["authorization_kind"] | null;
          brand_id: string;
          cancelled_reason: string | null;
          created_at: string;
          created_by: string | null;
          currency: string;
          deleted_at: string | null;
          deleted_by: string | null;
          discount_amount: number;
          due_on: string;
          due_on_source: Database["purchasing"]["Enums"]["due_on_source"];
          edited_by: string[];
          exempt_amount: number;
          group_id: string;
          id: string;
          internal_tax_amount: number;
          invoice_class: Database["purchasing"]["Enums"]["invoice_class"];
          issued_on: string;
          issuer_tax_id: string | null;
          legal_entity_id: string | null;
          legal_entity_tax_id: string | null;
          loaded_by: string;
          net_amount: number;
          notes: string | null;
          number: number;
          observed_reason: string | null;
          perception_amount: number;
          point_of_sale: number | null;
          receiver_tax_id: string | null;
          remito_refs: string | null;
          restaurant_id: string;
          rounding_amount: number;
          status: Database["purchasing"]["Enums"]["invoice_status"];
          supplier_balance_amount: number | null;
          supplier_id: string;
          supplier_order_ref: string | null;
          total_amount: number;
          updated_at: string;
          updated_by: string | null;
          vat_amount: number;
        };
        SetofOptions: {
          from: "*";
          to: "invoices";
          isOneToOne: true;
          isSetofReturn: false;
        };
      };
      apply_lower_po_approval: { Args: { p_request_id: string }; Returns: undefined };
      apply_order_approval: { Args: { p_request_id: string }; Returns: undefined };
      apply_payment_credit: {
        Args: { p_allocations: Json; p_payment_id: string; p_reason: string };
        Returns: Json;
      };
      apply_receipt_cash: { Args: { p_payment_id: string }; Returns: number };
      approve_invoice: {
        Args: { p_id: string; p_reason: string; p_version?: string };
        Returns: Json;
      };
      can_in_restaurant: {
        Args: { p_permission: string; p_restaurant_id: string };
        Returns: boolean;
      };
      can_map_articles: { Args: { p_group_id: string }; Returns: boolean };
      can_read_own_document: { Args: { p_name: string }; Returns: boolean };
      can_see_payment: { Args: { p_group_id: string }; Returns: boolean };
      can_upload_document: { Args: { p_name: string }; Returns: boolean };
      cancel_invoice: { Args: { p_id: string; p_reason: string }; Returns: Json };
      cancel_order: { Args: { p_id: string; p_reason: string }; Returns: Json };
      cash_to_confirm: {
        Args: { p_restaurant_id?: string };
        Returns: {
          order_number: string;
          paid_on: string;
          payment_amount: number;
          payment_id: string;
          purchase_order_id: string;
          receipt_id: string;
          restaurant_id: string;
          restaurant_name: string;
          supplier_id: string;
          supplier_name: string;
        }[];
      };
      check_invoice: {
        Args: { p_id: string };
        Returns: Database["purchasing"]["Enums"]["invoice_status"];
      };
      check_invoice_internal: {
        Args: { p_id: string };
        Returns: Database["purchasing"]["Enums"]["invoice_status"];
      };
      check_payment_lines: { Args: { p_lines: Json }; Returns: undefined };
      close_article: {
        Args: {
          p_a: Omit<
            Database["purchasing"]["Tables"]["unmapped_articles"]["Row"],
            Database["purchasing"]["Tables"]["unmapped_articles"]["ComputedFields"]
          >;
          p_product_id: string;
        };
        Returns: undefined;
      };
      close_receipt: {
        Args: {
          p_cash_paid_amount: number;
          p_id: string;
          p_lines: Json;
          p_paper_kind: Database["purchasing"]["Enums"]["paper_kind"];
          p_paper_number: string;
          p_reason: string;
        };
        Returns: Json;
      };
      confirm_cash_payment: {
        Args: { p_amount: number; p_id: string; p_reason: string };
        Returns: Json;
      };
      correct_price_list: {
        Args: { p_confirm_review?: boolean; p_id: string; p_items: Json; p_reason: string };
        Returns: Json;
      };
      create_invoice: {
        Args: {
          p_header: Json;
          p_order_ids: string[];
          p_reason: string;
          p_restaurant_id: string;
          p_supplier_id: string;
        };
        Returns: Json;
      };
      create_price_list: {
        Args: {
          p_items: Json;
          p_notes: string;
          p_reason: string;
          p_received_on: string;
          p_supplier_id: string;
          p_valid_from: string;
        };
        Returns: Json;
      };
      create_supplier: {
        Args: { p_group_id: string; p_name: string; p_reason: string; p_tax_id: string };
        Returns: string;
      };
      create_supplier_internal: {
        Args: { p_group_id: string; p_name: string; p_tax_id: string };
        Returns: string;
      };
      days_from: { Args: { p_value: Json }; Returns: number[] };
      discard_article: { Args: { p_id: string; p_reason: string }; Returns: Json };
      dispatchable: {
        Args: { p_channel: Database["purchasing"]["Enums"]["channel"]; p_source_table: string };
        Returns: boolean;
      };
      distinct_billing_modes: {
        Args: { p_modes: Database["purchasing"]["Enums"]["billing_mode"][] };
        Returns: boolean;
      };
      document_parts: {
        Args: { p_name: string };
        Returns: {
          group_id: string;
          source_id: string;
          source_table: string;
        }[];
      };
      expected_delivery: { Args: { p_from: string; p_supplier_id: string }; Returns: string };
      expected_invoice_price: {
        Args: { p_is_a: boolean; p_list_id: string; p_product_id: string };
        Returns: {
          bonus_per_unit_amount: number;
          bonus1_pct: number;
          bonus2_pct: number;
          expected_price: number;
          list_price: number;
          vat_rate: number;
        }[];
      };
      find_queued_article: {
        Args: { p_name: string; p_sku: string; p_supplier_id: string };
        Returns: string;
      };
      import_suppliers: {
        Args: { p_confirm: boolean; p_group_id: string; p_reason: string; p_rows: Json };
        Returns: Json;
      };
      invoice_access: { Args: { p_id: string }; Returns: Json };
      invoice_balance: { Args: { p_id: string }; Returns: number };
      invoice_is_a: {
        Args: { p_class: Database["purchasing"]["Enums"]["invoice_class"] };
        Returns: boolean;
      };
      invoice_label: {
        Args: {
          p_class: Database["purchasing"]["Enums"]["invoice_class"];
          p_number: number;
          p_point_of_sale: number;
        };
        Returns: string;
      };
      invoice_list: {
        Args: {
          p_from?: string;
          p_limit?: number;
          p_offset?: number;
          p_restaurant_id?: string;
          p_status?: string;
          p_supplier_id?: string;
          p_to?: string;
        };
        Returns: {
          due_on: string;
          failed: string[];
          id: string;
          invoice_class: Database["purchasing"]["Enums"]["invoice_class"];
          issued_on: string;
          number: number;
          point_of_sale: number;
          restaurant_id: string;
          restaurant_name: string;
          status: Database["purchasing"]["Enums"]["invoice_status"];
          supplier_id: string;
          supplier_name: string;
          total: number;
          total_amount: number;
        }[];
      };
      invoice_payments: { Args: { p_invoice_id: string }; Returns: Json };
      invoice_status_matches: {
        Args: {
          p_created_by: string;
          p_due_on: string;
          p_filter: string;
          p_id: string;
          p_restaurant_id: string;
          p_status: Database["purchasing"]["Enums"]["invoice_status"];
        };
        Returns: boolean;
      };
      invoice_summary: { Args: { p_restaurant_id?: string }; Returns: Json };
      invoice_supplier_counts: {
        Args: { p_from?: string; p_restaurant_id?: string; p_status?: string; p_to?: string };
        Returns: {
          supplier_id: string;
          supplier_name: string;
          total: number;
        }[];
      };
      invoiceable_orders: {
        Args: { p_restaurant_id: string; p_supplier_id?: string };
        Returns: {
          id: string;
          lines: number;
          number: string;
          received_on: string;
          status: Database["purchasing"]["Enums"]["po_status"];
          supplier_id: string;
          supplier_name: string;
        }[];
      };
      link_article: {
        Args: { p_id: string; p_purchase_product_id: string; p_reason: string };
        Returns: Json;
      };
      list_frequency_days: {
        Args: { p_frequency: Database["purchasing"]["Enums"]["list_frequency"] };
        Returns: number;
      };
      mail_account_credentials: {
        Args: { p_id: string };
        Returns: {
          from_address: string;
          id: string;
          password: string;
          smtp_host: string;
          smtp_port: number;
          username: string;
        }[];
      };
      mark_mail_account: {
        Args: { p_detail: string; p_id: string; p_status: string };
        Returns: undefined;
      };
      mark_message: { Args: { p_error?: string; p_id: string; p_sent: boolean }; Returns: Json };
      match_article: {
        Args: { p_name: string; p_sku: string; p_supplier_id: string };
        Returns: string;
      };
      match_invoice_article: {
        Args: {
          p_inv: Omit<
            Database["purchasing"]["Tables"]["invoices"]["Row"],
            Database["purchasing"]["Tables"]["invoices"]["ComputedFields"]
          >;
          p_name: string;
          p_sku: string;
        };
        Returns: {
          is_new: boolean;
          purchase_product_id: string;
          unmapped_article_id: string;
        }[];
      };
      message_mail_accounts: {
        Args: { p_ids: string[] };
        Returns: {
          mail_account_id: string;
          message_id: string;
        }[];
      };
      message_restaurant: {
        Args: { p_source_id: string; p_source_table: string };
        Returns: string;
      };
      money_text: { Args: { p_value: number }; Returns: string };
      movement_rank: { Args: { p_kind: string }; Returns: number };
      net_list_price: {
        Args: {
          p_bonus_per_unit_amount: number;
          p_bonus1_pct: number;
          p_bonus2_pct: number;
          p_list_price: number;
        };
        Returns: number;
      };
      next_messages_to_send: {
        Args: { p_limit?: number };
        Returns: {
          body: string;
          id: string;
          subject: string;
          target: string;
        }[];
      };
      next_order_number: { Args: { p_code: string; p_group_id: string }; Returns: string };
      next_payment_order_number: {
        Args: { p_group_id: string; p_legal_entity_id: string };
        Returns: string;
      };
      normalize_name: { Args: { p_name: string }; Returns: string };
      normalize_sku: { Args: { p_sku: string }; Returns: string };
      notify_account_change: {
        Args: {
          p_notes: string[];
          p_supplier: Omit<
            Database["catalog"]["Tables"]["suppliers"]["Row"],
            Database["catalog"]["Tables"]["suppliers"]["ComputedFields"]
          >;
        };
        Returns: undefined;
      };
      notify_due_payments: { Args: { p_day?: string }; Returns: number };
      notify_expired_price_lists: { Args: Record<PropertyKey, never>; Returns: number };
      notify_request_failed: { Args: { p_message_id: string }; Returns: undefined };
      notify_requester: {
        Args: {
          p_body: string;
          p_o: Omit<
            Database["purchasing"]["Tables"]["purchase_orders"]["Row"],
            Database["purchasing"]["Tables"]["purchase_orders"]["ComputedFields"]
          >;
          p_title: string;
        };
        Returns: undefined;
      };
      notify_unmapped: { Args: { p_count: number; p_supplier_id: string }; Returns: undefined };
      notify_unmapped_invoice: {
        Args: {
          p_count: number;
          p_inv: Omit<
            Database["purchasing"]["Tables"]["invoices"]["Row"],
            Database["purchasing"]["Tables"]["invoices"]["ComputedFields"]
          >;
        };
        Returns: undefined;
      };
      number_text: { Args: { p_value: number }; Returns: string };
      order_catalog: {
        Args: { p_restaurant_id: string; p_supplier_id: string };
        Returns: {
          billed_by_weight: boolean;
          code: string;
          content_per_unit: number;
          content_unit: string;
          description: string;
          estimated_weight_per_unit: number;
          last_ordered_on: string;
          list_includes_vat: boolean;
          list_price: number;
          package_name: string;
          purchase_product_id: string;
          recent: boolean;
          supplier_sku: string;
          times_ordered: number;
          units_per_package: number;
        }[];
      };
      order_document: { Args: { p_order_id: string }; Returns: Json };
      order_ingredient_search: {
        Args: { p_query: string; p_restaurant_id: string };
        Returns: {
          code: string;
          id: string;
          name: string;
          unit_name: string;
        }[];
      };
      order_lines: {
        Args: { p_order_id: string };
        Returns: {
          billed_by_weight: boolean;
          estimated_kg: number;
          ingredient_id: string;
          line_note: string;
          line_order: number;
          name: string;
          package_name: string;
          purchase_product_id: string;
          quantity: number;
          received_quantity: number;
          supplier_sku: string;
          unit_name: string;
          without_invoice_name: boolean;
        }[];
      };
      order_list: {
        Args: {
          p_from?: string;
          p_limit?: number;
          p_mine?: boolean;
          p_offset?: number;
          p_restaurant_id?: string;
          p_status?: string;
          p_supplier_id?: string;
          p_to?: string;
        };
        Returns: {
          created_at: string;
          expected_delivery_on: string;
          id: string;
          lines: number;
          mine: boolean;
          news: number;
          number: string;
          restaurant_id: string;
          restaurant_name: string;
          status: Database["purchasing"]["Enums"]["po_status"];
          supplier_id: string;
          supplier_name: string;
          total: number;
        }[];
      };
      order_message: { Args: { p_order_id: string }; Returns: string };
      order_receipts: {
        Args: { p_order_id: string };
        Returns: {
          closed_at: string;
          id: string;
          received_by_name: string;
          result: Database["purchasing"]["Enums"]["receipt_result"];
          status: Database["purchasing"]["Enums"]["receipt_status"];
        }[];
      };
      order_supplier_counts: {
        Args: {
          p_from?: string;
          p_mine?: boolean;
          p_restaurant_id?: string;
          p_status?: string;
          p_to?: string;
        };
        Returns: {
          supplier_id: string;
          supplier_name: string;
          total: number;
        }[];
      };
      order_supplier_info: {
        Args: { p_restaurant_id: string; p_supplier_id: string };
        Returns: Json;
      };
      payable_invoices: { Args: { p_restaurant_id: string; p_supplier_id: string }; Returns: Json };
      payment_message: { Args: { p_id: string }; Returns: string };
      payment_order_detail: { Args: { p_id: string }; Returns: Json };
      payment_order_list: {
        Args: {
          p_limit?: number;
          p_offset?: number;
          p_restaurant_id?: string;
          p_supplier_id?: string;
        };
        Returns: {
          id: string;
          methods: string[];
          number: string;
          paid_on: string;
          payer_name: string;
          restaurant_id: string;
          restaurant_name: string;
          status: Database["purchasing"]["Enums"]["payment_order_status"];
          supplier_id: string;
          supplier_name: string;
          total: number;
          total_amount: number;
        }[];
      };
      payment_order_message: { Args: { p_id: string }; Returns: string };
      payment_order_supplier_counts: {
        Args: { p_restaurant_id?: string };
        Returns: {
          supplier_id: string;
          supplier_name: string;
          total: number;
        }[];
      };
      payment_schedule_list: {
        Args: {
          p_limit?: number;
          p_offset?: number;
          p_restaurant_id?: string;
          p_supplier_id?: string;
          p_tab?: string;
        };
        Returns: {
          balance_amount: number;
          days_left: number;
          due_on: string;
          due_state: string;
          invoice_class: Database["purchasing"]["Enums"]["invoice_class"];
          invoice_id: string;
          issued_on: string;
          number: number;
          point_of_sale: number;
          restaurant_id: string;
          restaurant_name: string;
          supplier_id: string;
          supplier_name: string;
          total: number;
          total_amount: number;
        }[];
      };
      payment_summary: { Args: { p_restaurant_id?: string }; Returns: Json };
      payment_supplier_counts: {
        Args: { p_restaurant_id?: string; p_tab?: string };
        Returns: {
          supplier_id: string;
          supplier_name: string;
          total: number;
        }[];
      };
      payment_unapplied: { Args: { p_id: string }; Returns: number };
      pending_article: {
        Args: { p_id: string };
        Returns: {
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          found_in: Database["purchasing"]["Enums"]["article_source"];
          group_id: string;
          id: string;
          normalized_name: string;
          package_hint: string | null;
          purchase_product_id: string | null;
          raw_name: string;
          resolved_at: string | null;
          resolved_by: string | null;
          source_id: string | null;
          status: Database["purchasing"]["Enums"]["unmapped_status"];
          suggested_product_id: string | null;
          supplier_id: string;
          supplier_sku: string | null;
          updated_at: string;
          updated_by: string | null;
        };
        SetofOptions: {
          from: "*";
          to: "unmapped_articles";
          isOneToOne: true;
          isSetofReturn: false;
        };
      };
      pending_unmapped_count: { Args: Record<PropertyKey, never>; Returns: number };
      plain_line: { Args: { p_max: number; p_text: string }; Returns: string };
      price_line_check: {
        Args: { p_group_id: string; p_net: number; p_previous: number; p_product_id: string };
        Returns: Json;
      };
      price_line_product: { Args: { p_item: Json; p_supplier_id: string }; Returns: string };
      price_list_at: { Args: { p_date: string; p_supplier_id: string }; Returns: string };
      price_list_changes: {
        Args: { p_price_list_id: string };
        Returns: {
          change_pct: number;
          net_price: number;
          over_threshold: boolean;
          per_use_price: number;
          per_use_unit: string;
          previous_net_price: number;
          purchase_product_id: string;
          raw_name: string;
          review: boolean;
        }[];
      };
      price_list_expired: { Args: { p_id: string }; Returns: boolean };
      price_list_expired_internal: { Args: { p_id: string }; Returns: boolean };
      price_list_list: {
        Args: { p_limit?: number; p_offset?: number; p_status?: string; p_supplier_id?: string };
        Returns: {
          expired: boolean;
          id: string;
          items: number;
          queued: number;
          received_on: string;
          status: Database["purchasing"]["Enums"]["price_list_status"];
          supplier_id: string;
          supplier_name: string;
          total: number;
          valid_from: string;
          version: number;
        }[];
      };
      price_list_preview: { Args: { p_items: Json; p_supplier_id: string }; Returns: Json };
      price_list_request: { Args: { p_supplier_id: string }; Returns: Json };
      price_list_request_email: { Args: { p_supplier_id: string }; Returns: string };
      price_list_request_text: { Args: { p_supplier_id: string }; Returns: Json };
      price_list_review_count: { Args: { p_list_id: string }; Returns: number };
      price_list_supplier_counts: {
        Args: { p_status?: string };
        Returns: {
          supplier_id: string;
          supplier_name: string;
          total: number;
        }[];
      };
      price_list_trends: {
        Args: { p_price_list_id: string };
        Returns: {
          month_ref_price: number;
          monthly_pct: number;
          net_price: number;
          purchase_product_id: string;
          year_ref_price: number;
          yearly_pct: number;
        }[];
      };
      purchasing_dashboard: { Args: { p_restaurant_id?: string }; Returns: Json };
      qty_text: { Args: { p_value: number }; Returns: string };
      raise_friendly: {
        Args: { p_constraint: string; p_message: string; p_state: string };
        Returns: undefined;
      };
      raise_invoice_error: {
        Args: { p_constraint: string; p_message: string; p_state: string };
        Returns: undefined;
      };
      raise_order_error: {
        Args: { p_constraint: string; p_message: string; p_state: string };
        Returns: undefined;
      };
      raise_payment_error: {
        Args: { p_constraint: string; p_message: string; p_state: string };
        Returns: undefined;
      };
      raise_price_list_error: {
        Args: { p_constraint: string; p_message: string; p_state: string };
        Returns: undefined;
      };
      raise_receipt_error: {
        Args: { p_constraint: string; p_message: string; p_state: string };
        Returns: undefined;
      };
      receipt_detail: { Args: { p_id: string }; Returns: Json };
      receipt_photo_ok: { Args: { p_name: string }; Returns: boolean };
      receipt_stock_quantity: {
        Args: {
          p_ingredient_id: string;
          p_product_id: string;
          p_quantity: number;
          p_unit_id: string;
          p_weight_kg: number;
        };
        Returns: number;
      };
      receivable_orders: {
        Args: { p_restaurant_id: string };
        Returns: {
          expected_delivery_on: string;
          id: string;
          number: string;
          open_receipt_id: string;
          pending_lines: number;
          status: Database["purchasing"]["Enums"]["po_status"];
          supplier_id: string;
          supplier_name: string;
        }[];
      };
      receivable_suppliers: {
        Args: { p_restaurant_id: string };
        Returns: {
          id: string;
          name: string;
        }[];
      };
      record_order_news: {
        Args: {
          p_id: string;
          p_kind: Database["purchasing"]["Enums"]["po_event_kind"];
          p_message: string;
        };
        Returns: Json;
      };
      register_payment: {
        Args: {
          p_account_id: string;
          p_allocations: Json;
          p_amount: number;
          p_method: Database["purchasing"]["Enums"]["payment_method"];
          p_paid_on: string;
          p_reason: string;
          p_reference: string;
          p_restaurant_id: string;
          p_supplier_id: string;
        };
        Returns: Json;
      };
      register_payment_order: {
        Args: {
          p_allocations: Json;
          p_legal_entity_id: string;
          p_lines: Json;
          p_notes: string;
          p_paid_on: string;
          p_reason: string;
          p_restaurant_id: string;
          p_supplier_id: string;
        };
        Returns: Json;
      };
      release_invoice: {
        Args: { p_approver: string; p_id: string; p_run_id: string };
        Returns: undefined;
      };
      release_messages: { Args: { p_ids: string[] }; Returns: undefined };
      release_overpayment: { Args: { p_invoice_id: string }; Returns: number };
      remember_list_aliases: { Args: { p_list_id: string }; Returns: number };
      remind_unmapped_articles: { Args: { p_now?: string }; Returns: number };
      request_lower_po_approval: {
        Args: { p_reason: string; p_supplier_id: string };
        Returns: Json;
      };
      resolve_article: {
        Args: {
          p_content_per_unit: number;
          p_content_unit: string;
          p_details: Json;
          p_id: string;
          p_ingredient_id: string;
          p_package_unit: string;
          p_reason: string;
          p_units_per_package: number;
        };
        Returns: Json;
      };
      run_invoice_checks: { Args: { p_id: string }; Returns: Json };
      save_invoice: {
        Args: { p_header: Json; p_id: string; p_lines: Json; p_reason: string; p_taxes: Json };
        Returns: Json;
      };
      save_order_draft: {
        Args: {
          p_expected_on: string;
          p_lines: Json;
          p_notes: string;
          p_order_id: string;
          p_reason: string;
          p_restaurant_id: string;
          p_supplier_id: string;
        };
        Returns: Json;
      };
      save_order_draft_internal: {
        Args: {
          p_expected_on: string;
          p_lines: Json;
          p_notes: string;
          p_order_id: string;
          p_reason: string;
          p_restaurant_id: string;
          p_supplier_id: string;
        };
        Returns: Json;
      };
      save_supplier_sheet: {
        Args: {
          p_changes: Json;
          p_expected_stamp: string;
          p_reason: string;
          p_supplier_id: string;
        };
        Returns: Json;
      };
      save_supplier_sheet_internal: {
        Args: { p_changes: Json; p_supplier_id: string };
        Returns: Json;
      };
      send_order_internal: { Args: { p_order_id: string }; Returns: undefined };
      set_supplier_active: {
        Args: { p_active: boolean; p_id: string; p_reason: string };
        Returns: Json;
      };
      start_receipt: { Args: { p_order_id: string; p_restaurant_id?: string }; Returns: Json };
      start_receipt_without_order: {
        Args: { p_restaurant_id: string; p_supplier_id: string };
        Returns: Json;
      };
      storable_sku: { Args: { p_sku: string }; Returns: string };
      submit_order: { Args: { p_id: string; p_reason: string }; Returns: Json };
      supplier_account: {
        Args: { p_movements?: number; p_restaurant_id?: string; p_supplier_id: string };
        Returns: Json;
      };
      supplier_list: {
        Args: {
          p_active?: boolean;
          p_category_id?: string;
          p_channel?: Database["purchasing"]["Enums"]["channel"];
          p_desc?: boolean;
          p_limit?: number;
          p_offset?: number;
          p_search?: string;
          p_sort?: string;
        };
        Returns: Json;
      };
      supplier_product_ranking: {
        Args: { p_restaurant_id: string; p_supplier_id: string };
        Returns: {
          billed_by_weight: boolean;
          code: string;
          content_per_unit: number;
          content_unit: string;
          description: string;
          estimated_weight_per_unit: number;
          package_name: string;
          purchase_product_id: string;
          supplier_sku: string;
          times_ordered: number;
          units_per_package: number;
        }[];
      };
      supplier_rubro_counts: {
        Args: {
          p_active?: boolean;
          p_channel?: Database["purchasing"]["Enums"]["channel"];
          p_search?: string;
        };
        Returns: {
          category_id: string;
          category_name: string;
          total: number;
        }[];
      };
      supplier_sheet_stamp_internal: { Args: { p_id: string }; Returns: string };
      supplier_sheet_state: { Args: { p_id: string }; Returns: Json };
      text_or: { Args: { p_key: string; p_obj: Json; p_old: string }; Returns: string };
      trigger_dispatch: { Args: Record<PropertyKey, never>; Returns: boolean };
      users_who_map: { Args: { p_group_id: string }; Returns: string[] };
      users_with_permission: {
        Args: { p_group_id: string; p_permission: string };
        Returns: string[];
      };
      valid_channel_target: {
        Args: { p_channel: Database["purchasing"]["Enums"]["channel"]; p_target: string };
        Returns: boolean;
      };
      valid_days: { Args: { p_days: number[] }; Returns: boolean };
      visible_document_paths: { Args: Record<PropertyKey, never>; Returns: string[] };
      void_payment: { Args: { p_id: string; p_reason: string }; Returns: Json };
      void_payment_internal: { Args: { p_id: string; p_reason: string }; Returns: Json };
      void_payment_order: { Args: { p_id: string; p_reason: string }; Returns: Json };
      void_price_list: { Args: { p_id: string; p_reason: string }; Returns: Json };
      write_invoice_lines: {
        Args: {
          p_inv: Omit<
            Database["purchasing"]["Tables"]["invoices"]["Row"],
            Database["purchasing"]["Tables"]["invoices"]["ComputedFields"]
          >;
          p_lines: Json;
        };
        Returns: number;
      };
      write_invoice_taxes: {
        Args: {
          p_inv: Omit<
            Database["purchasing"]["Tables"]["invoices"]["Row"],
            Database["purchasing"]["Tables"]["invoices"]["ComputedFields"]
          >;
          p_taxes: Json;
        };
        Returns: undefined;
      };
    };
    Enums: {
      article_source: "price_list" | "invoice" | "receipt";
      authorization_kind: "cae" | "cai" | "caea";
      billing_mode:
        | "a"
        | "b"
        | "c"
        | "invoice_remito"
        | "remito_then_invoice"
        | "non_fiscal"
        | "handwritten_note";
      channel: "whatsapp" | "email" | "supplier_portal";
      doc_kind:
        | "price_list"
        | "other"
        | "receipt_original"
        | "receipt_signed"
        | "product_issue"
        | "invoice_original"
        | "credit_note"
        | "payment_receipt";
      due_on_source: "printed" | "terms";
      invoice_check_kind:
        "quantity" | "price" | "mapping" | "totals" | "legal_entity" | "order" | "notes";
      invoice_class:
        | "invoice_a"
        | "invoice_b"
        | "invoice_c"
        | "invoice_remito_a"
        | "non_fiscal"
        | "handwritten_note";
      invoice_line_class:
        "product" | "freight" | "service" | "rounding" | "deposit" | "free_of_charge";
      invoice_status:
        "loaded" | "in_control" | "observed" | "approved" | "released" | "paid" | "cancelled";
      invoice_tax_kind: "iibb" | "vat_perception" | "municipal" | "other";
      list_frequency: "weekly" | "biweekly" | "monthly";
      message_status: "queued" | "sent" | "failed" | "cancelled";
      note_kind: "credit" | "debit" | "discount";
      paper_kind:
        | "invoice"
        | "invoice_remito"
        | "remito"
        | "electronic_remito"
        | "non_fiscal"
        | "handwritten_note";
      payment_method: "cash" | "transfer" | "check" | "echeq" | "card" | "electronic_code";
      payment_order_status: "registered" | "voided";
      payment_status: "to_confirm" | "registered" | "receipt_queued" | "voided";
      payment_terms: "cash" | "cash_on_delivery" | "same_day_transfer" | "account";
      po_event_kind: "news" | "shortage" | "delivery_change" | "note" | "cancelled";
      po_status:
        | "draft"
        | "pending_approval"
        | "sent"
        | "with_news"
        | "partially_received"
        | "received"
        | "closed"
        | "cancelled";
      price_list_status: "received" | "accepted" | "replaced" | "voided";
      receipt_issue: "missing" | "extra" | "different_product" | "quality" | "expired";
      receipt_result: "complete" | "partial" | "with_differences";
      receipt_status: "open" | "closed";
      unmapped_status: "pending" | "resolved" | "discarded";
    };
    CompositeTypes: {
      [_ in never]: never;
    };
  };
  recipes: {
    Tables: {
      component_base_quantities: {
        Row: {
          base_quantity: number;
          base_unit_id: string;
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          group_id: string;
          id: string;
          recipe_component_id: string;
          recipe_version_id: string;
          updated_at: string;
          updated_by: string | null;
        };
        ComputedFields: never;
        Insert: {
          base_quantity: number;
          base_unit_id: string;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id: string;
          id?: string;
          recipe_component_id: string;
          recipe_version_id: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Update: {
          base_quantity?: number;
          base_unit_id?: string;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id?: string;
          id?: string;
          recipe_component_id?: string;
          recipe_version_id?: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Relationships: [
          {
            foreignKeyName: "component_base_quantities_recipe_component_id_fkey";
            columns: ["recipe_component_id"];
            isOneToOne: false;
            referencedRelation: "recipe_components";
            referencedColumns: ["id"];
          },
          {
            foreignKeyName: "component_base_quantities_recipe_version_id_fkey";
            columns: ["recipe_version_id"];
            isOneToOne: false;
            referencedRelation: "recipe_versions";
            referencedColumns: ["id"];
          },
        ];
      };
      recipe_assignments: {
        Row: {
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          group_id: string;
          id: string;
          recipe_id: string;
          restaurant_id: string;
          updated_at: string;
          updated_by: string | null;
          valid_from: string;
          valid_to: string | null;
        };
        ComputedFields: never;
        Insert: {
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id: string;
          id?: string;
          recipe_id: string;
          restaurant_id: string;
          updated_at?: string;
          updated_by?: string | null;
          valid_from: string;
          valid_to?: string | null;
        };
        Update: {
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id?: string;
          id?: string;
          recipe_id?: string;
          restaurant_id?: string;
          updated_at?: string;
          updated_by?: string | null;
          valid_from?: string;
          valid_to?: string | null;
        };
        Relationships: [
          {
            foreignKeyName: "recipe_assignments_recipe_fkey";
            columns: ["recipe_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "recipes";
            referencedColumns: ["id", "group_id"];
          },
        ];
      };
      recipe_categories: {
        Row: {
          code: string | null;
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          description: string | null;
          group_id: string;
          icon: Database["catalog"]["Enums"]["category_icon"] | null;
          id: string;
          is_active: boolean;
          kind: Database["recipes"]["Enums"]["category_class"] | null;
          name: string;
          parent_id: string | null;
          updated_at: string;
          updated_by: string | null;
        };
        ComputedFields: never;
        Insert: {
          code?: string | null;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          description?: string | null;
          group_id: string;
          icon?: Database["catalog"]["Enums"]["category_icon"] | null;
          id?: string;
          is_active?: boolean;
          kind?: Database["recipes"]["Enums"]["category_class"] | null;
          name: string;
          parent_id?: string | null;
          updated_at?: string;
          updated_by?: string | null;
        };
        Update: {
          code?: string | null;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          description?: string | null;
          group_id?: string;
          icon?: Database["catalog"]["Enums"]["category_icon"] | null;
          id?: string;
          is_active?: boolean;
          kind?: Database["recipes"]["Enums"]["category_class"] | null;
          name?: string;
          parent_id?: string | null;
          updated_at?: string;
          updated_by?: string | null;
        };
        Relationships: [
          {
            foreignKeyName: "recipe_categories_parent_fkey";
            columns: ["parent_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "recipe_categories";
            referencedColumns: ["id", "group_id"];
          },
        ];
      };
      recipe_components: {
        Row: {
          brand_id: string | null;
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          group_id: string;
          id: string;
          ingredient_id: string | null;
          line_order: number;
          measure_content: number | null;
          measure_count: number | null;
          measure_manual: boolean;
          measure_name: string | null;
          measure_unit_id: string | null;
          no_scale: boolean;
          notes: string | null;
          practical_measure_id: string | null;
          quantity: number;
          quantity_basis: Database["recipes"]["Enums"]["quantity_basis"];
          recipe_version_id: string;
          restaurant_id: string | null;
          sub_recipe_id: string | null;
          unit_id: string;
          updated_at: string;
          updated_by: string | null;
          yield_profile_id: string | null;
        };
        ComputedFields: never;
        Insert: {
          brand_id?: string | null;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id: string;
          id?: string;
          ingredient_id?: string | null;
          line_order: number;
          measure_content?: number | null;
          measure_count?: number | null;
          measure_manual?: boolean;
          measure_name?: string | null;
          measure_unit_id?: string | null;
          no_scale?: boolean;
          notes?: string | null;
          practical_measure_id?: string | null;
          quantity: number;
          quantity_basis?: Database["recipes"]["Enums"]["quantity_basis"];
          recipe_version_id: string;
          restaurant_id?: string | null;
          sub_recipe_id?: string | null;
          unit_id: string;
          updated_at?: string;
          updated_by?: string | null;
          yield_profile_id?: string | null;
        };
        Update: {
          brand_id?: string | null;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id?: string;
          id?: string;
          ingredient_id?: string | null;
          line_order?: number;
          measure_content?: number | null;
          measure_count?: number | null;
          measure_manual?: boolean;
          measure_name?: string | null;
          measure_unit_id?: string | null;
          no_scale?: boolean;
          notes?: string | null;
          practical_measure_id?: string | null;
          quantity?: number;
          quantity_basis?: Database["recipes"]["Enums"]["quantity_basis"];
          recipe_version_id?: string;
          restaurant_id?: string | null;
          sub_recipe_id?: string | null;
          unit_id?: string;
          updated_at?: string;
          updated_by?: string | null;
          yield_profile_id?: string | null;
        };
        Relationships: [
          {
            foreignKeyName: "recipe_components_sub_recipe_fkey";
            columns: ["sub_recipe_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "recipes";
            referencedColumns: ["id", "group_id"];
          },
          {
            foreignKeyName: "recipe_components_version_fkey";
            columns: ["recipe_version_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "recipe_versions";
            referencedColumns: ["id", "group_id"];
          },
        ];
      };
      recipe_media: {
        Row: {
          brand_id: string | null;
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          description: string | null;
          group_id: string;
          id: string;
          kind: Database["recipes"]["Enums"]["media_kind"];
          recipe_id: string;
          recipe_version_id: string;
          restaurant_id: string | null;
          storage_path: string;
          updated_at: string;
          updated_by: string | null;
        };
        ComputedFields: never;
        Insert: {
          brand_id?: string | null;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          description?: string | null;
          group_id: string;
          id?: string;
          kind: Database["recipes"]["Enums"]["media_kind"];
          recipe_id: string;
          recipe_version_id: string;
          restaurant_id?: string | null;
          storage_path: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Update: {
          brand_id?: string | null;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          description?: string | null;
          group_id?: string;
          id?: string;
          kind?: Database["recipes"]["Enums"]["media_kind"];
          recipe_id?: string;
          recipe_version_id?: string;
          restaurant_id?: string | null;
          storage_path?: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Relationships: [
          {
            foreignKeyName: "recipe_media_recipe_fkey";
            columns: ["recipe_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "recipes";
            referencedColumns: ["id", "group_id"];
          },
          {
            foreignKeyName: "recipe_media_version_fkey";
            columns: ["recipe_version_id", "recipe_id"];
            isOneToOne: false;
            referencedRelation: "recipe_versions";
            referencedColumns: ["id", "recipe_id"];
          },
        ];
      };
      recipe_step_dependencies: {
        Row: {
          brand_id: string | null;
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          depends_on_step_id: string;
          group_id: string;
          id: string;
          restaurant_id: string | null;
          step_id: string;
          updated_at: string;
          updated_by: string | null;
        };
        ComputedFields: never;
        Insert: {
          brand_id?: string | null;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          depends_on_step_id: string;
          group_id: string;
          id?: string;
          restaurant_id?: string | null;
          step_id: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Update: {
          brand_id?: string | null;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          depends_on_step_id?: string;
          group_id?: string;
          id?: string;
          restaurant_id?: string | null;
          step_id?: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Relationships: [
          {
            foreignKeyName: "recipe_step_dependencies_depends_fkey";
            columns: ["depends_on_step_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "recipe_steps";
            referencedColumns: ["id", "group_id"];
          },
          {
            foreignKeyName: "recipe_step_dependencies_step_fkey";
            columns: ["step_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "recipe_steps";
            referencedColumns: ["id", "group_id"];
          },
        ];
      };
      recipe_steps: {
        Row: {
          active_minutes: number;
          brand_id: string | null;
          control_point: string | null;
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          equipment: string | null;
          equipment_capacity: number | null;
          equipment_capacity_unit_id: string | null;
          equipment_id: string | null;
          group_id: string;
          id: string;
          instructions: string;
          kind: Database["recipes"]["Enums"]["step_kind"];
          passive_minutes: number;
          recipe_version_id: string;
          restaurant_id: string | null;
          sector: string | null;
          sector_id: string | null;
          step_number: number;
          updated_at: string;
          updated_by: string | null;
          workers: number | null;
        };
        ComputedFields: never;
        Insert: {
          active_minutes?: number;
          brand_id?: string | null;
          control_point?: string | null;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          equipment?: string | null;
          equipment_capacity?: number | null;
          equipment_capacity_unit_id?: string | null;
          equipment_id?: string | null;
          group_id: string;
          id?: string;
          instructions: string;
          kind?: Database["recipes"]["Enums"]["step_kind"];
          passive_minutes?: number;
          recipe_version_id: string;
          restaurant_id?: string | null;
          sector?: string | null;
          sector_id?: string | null;
          step_number: number;
          updated_at?: string;
          updated_by?: string | null;
          workers?: number | null;
        };
        Update: {
          active_minutes?: number;
          brand_id?: string | null;
          control_point?: string | null;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          equipment?: string | null;
          equipment_capacity?: number | null;
          equipment_capacity_unit_id?: string | null;
          equipment_id?: string | null;
          group_id?: string;
          id?: string;
          instructions?: string;
          kind?: Database["recipes"]["Enums"]["step_kind"];
          passive_minutes?: number;
          recipe_version_id?: string;
          restaurant_id?: string | null;
          sector?: string | null;
          sector_id?: string | null;
          step_number?: number;
          updated_at?: string;
          updated_by?: string | null;
          workers?: number | null;
        };
        Relationships: [
          {
            foreignKeyName: "recipe_steps_version_fkey";
            columns: ["recipe_version_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "recipe_versions";
            referencedColumns: ["id", "group_id"];
          },
        ];
      };
      recipe_versions: {
        Row: {
          approval_request_id: string | null;
          approved_by: string | null;
          brand_id: string | null;
          change_summary: string | null;
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          description: string | null;
          food_safety_category: Database["recipes"]["Enums"]["food_safety_category"] | null;
          group_id: string;
          id: string;
          portion_grams: number | null;
          portions: number | null;
          presentation_notes: string | null;
          previous_version_id: string | null;
          published_at: string | null;
          recipe_id: string;
          restaurant_id: string | null;
          review_requested_by: string | null;
          shelf_life_hours: number | null;
          status: Database["core"]["Enums"]["version_status"];
          storage_notes: string | null;
          target_yield_ratio: number | null;
          updated_at: string;
          updated_by: string | null;
          version_number: number;
          yield_quantity: number | null;
          yield_unit_id: string | null;
        };
        ComputedFields: never;
        Insert: {
          approval_request_id?: string | null;
          approved_by?: string | null;
          brand_id?: string | null;
          change_summary?: string | null;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          description?: string | null;
          food_safety_category?: Database["recipes"]["Enums"]["food_safety_category"] | null;
          group_id: string;
          id?: string;
          portion_grams?: number | null;
          portions?: number | null;
          presentation_notes?: string | null;
          previous_version_id?: string | null;
          published_at?: string | null;
          recipe_id: string;
          restaurant_id?: string | null;
          review_requested_by?: string | null;
          shelf_life_hours?: number | null;
          status?: Database["core"]["Enums"]["version_status"];
          storage_notes?: string | null;
          target_yield_ratio?: number | null;
          updated_at?: string;
          updated_by?: string | null;
          version_number: number;
          yield_quantity?: number | null;
          yield_unit_id?: string | null;
        };
        Update: {
          approval_request_id?: string | null;
          approved_by?: string | null;
          brand_id?: string | null;
          change_summary?: string | null;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          description?: string | null;
          food_safety_category?: Database["recipes"]["Enums"]["food_safety_category"] | null;
          group_id?: string;
          id?: string;
          portion_grams?: number | null;
          portions?: number | null;
          presentation_notes?: string | null;
          previous_version_id?: string | null;
          published_at?: string | null;
          recipe_id?: string;
          restaurant_id?: string | null;
          review_requested_by?: string | null;
          shelf_life_hours?: number | null;
          status?: Database["core"]["Enums"]["version_status"];
          storage_notes?: string | null;
          target_yield_ratio?: number | null;
          updated_at?: string;
          updated_by?: string | null;
          version_number?: number;
          yield_quantity?: number | null;
          yield_unit_id?: string | null;
        };
        Relationships: [
          {
            foreignKeyName: "recipe_versions_previous_fkey";
            columns: ["previous_version_id", "recipe_id"];
            isOneToOne: false;
            referencedRelation: "recipe_versions";
            referencedColumns: ["id", "recipe_id"];
          },
          {
            foreignKeyName: "recipe_versions_recipe_fkey";
            columns: ["recipe_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "recipes";
            referencedColumns: ["id", "group_id"];
          },
        ];
      };
      recipes: {
        Row: {
          brand_id: string | null;
          category_id: string | null;
          code: string;
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          group_id: string;
          id: string;
          is_active: boolean;
          name: string;
          recipe_type: Database["recipes"]["Enums"]["recipe_type"];
          restaurant_id: string | null;
          scope_type: Database["recipes"]["Enums"]["recipe_scope"];
          sector: string | null;
          sector_id: string | null;
          short_name: string | null;
          station: string | null;
          station_id: string | null;
          technical_owner_id: string | null;
          updated_at: string;
          updated_by: string | null;
          variant_of_recipe_id: string | null;
        };
        ComputedFields: never;
        Insert: {
          brand_id?: string | null;
          category_id?: string | null;
          code: string;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id: string;
          id?: string;
          is_active?: boolean;
          name: string;
          recipe_type: Database["recipes"]["Enums"]["recipe_type"];
          restaurant_id?: string | null;
          scope_type: Database["recipes"]["Enums"]["recipe_scope"];
          sector?: string | null;
          sector_id?: string | null;
          short_name?: string | null;
          station?: string | null;
          station_id?: string | null;
          technical_owner_id?: string | null;
          updated_at?: string;
          updated_by?: string | null;
          variant_of_recipe_id?: string | null;
        };
        Update: {
          brand_id?: string | null;
          category_id?: string | null;
          code?: string;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id?: string;
          id?: string;
          is_active?: boolean;
          name?: string;
          recipe_type?: Database["recipes"]["Enums"]["recipe_type"];
          restaurant_id?: string | null;
          scope_type?: Database["recipes"]["Enums"]["recipe_scope"];
          sector?: string | null;
          sector_id?: string | null;
          short_name?: string | null;
          station?: string | null;
          station_id?: string | null;
          technical_owner_id?: string | null;
          updated_at?: string;
          updated_by?: string | null;
          variant_of_recipe_id?: string | null;
        };
        Relationships: [
          {
            foreignKeyName: "recipes_category_fkey";
            columns: ["category_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "recipe_categories";
            referencedColumns: ["id", "group_id"];
          },
          {
            foreignKeyName: "recipes_variant_fkey";
            columns: ["variant_of_recipe_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "recipes";
            referencedColumns: ["id", "group_id"];
          },
        ];
      };
    };
    Views: {
      top_categories: {
        Row: {
          category_class: Database["recipes"]["Enums"]["category_class"] | null;
          code: string | null;
          created_at: string | null;
          description: string | null;
          group_id: string | null;
          icon: Database["catalog"]["Enums"]["category_icon"] | null;
          id: string | null;
          is_active: boolean | null;
          name: string | null;
          updated_at: string | null;
        };
        ComputedFields: never;
        Relationships: [];
      };
    };
    Functions: {
      add_media: {
        Args: {
          p_description: string;
          p_kind: Database["recipes"]["Enums"]["media_kind"];
          p_reason: string;
          p_recipe_id: string;
          p_storage_path: string;
        };
        Returns: Json;
      };
      allowed: {
        Args: {
          p_brand_id: string;
          p_group_id: string;
          p_permission: string;
          p_restaurant_id: string;
        };
        Returns: boolean;
      };
      apply_publish_version: { Args: { p_request_id: string }; Returns: undefined };
      archive_category: { Args: { p_id: string; p_reason: string }; Returns: undefined };
      archive_recipe: { Args: { p_reason: string; p_recipe_id: string }; Returns: Json };
      can_manage_category: {
        Args: { p_class: Database["recipes"]["Enums"]["category_class"]; p_group_id: string };
        Returns: boolean;
      };
      can_see_version: { Args: { p_version_id: string }; Returns: boolean };
      can_upload_media: { Args: { p_name: string }; Returns: boolean };
      can_view_recipe: { Args: { p_recipe_id: string }; Returns: boolean };
      can_work_recipe: { Args: { p_recipe_id: string }; Returns: boolean };
      category_overview: {
        Args: { p_group_id: string };
        Returns: {
          category_class: Database["recipes"]["Enums"]["category_class"];
          code: string;
          icon: Database["catalog"]["Enums"]["category_icon"];
          id: string;
          is_active: boolean;
          mismatched: number;
          name: string;
          used_in_recipes: boolean;
          uses: number;
        }[];
      };
      category_usage: {
        Args: Record<PropertyKey, never>;
        Returns: {
          category_id: string;
          recipes: number;
        }[];
      };
      code_prefix: {
        Args: { p_category_id: string; p_type: Database["recipes"]["Enums"]["recipe_type"] };
        Returns: string;
      };
      compare_versions: {
        Args: { p_new: string; p_old: string };
        Returns: {
          basis: Database["recipes"]["Enums"]["quantity_basis"];
          change: string;
          ingredient: string;
          new_quantity: number;
          old_quantity: number;
          unit: string;
        }[];
      };
      cooking_loss: {
        Args: { p_version_id: string };
        Returns: {
          factor: number;
          input_grams: number;
          output_grams: number;
          status: string;
        }[];
      };
      copy_version_content: { Args: { p_from: string; p_to: string }; Returns: undefined };
      create_category: {
        Args: { p_group_id: string; p_name: string; p_parent_id?: string; p_reason: string };
        Returns: string;
      };
      create_recipe: {
        Args: {
          p_brand_id: string;
          p_category_id: string;
          p_expected_code?: string;
          p_group_id: string;
          p_name: string;
          p_reason: string;
          p_restaurant_id: string;
          p_type: Database["recipes"]["Enums"]["recipe_type"];
        };
        Returns: Json;
      };
      create_top_category: {
        Args: {
          p_class: Database["recipes"]["Enums"]["category_class"];
          p_group_id: string;
          p_name: string;
          p_reason: string;
        };
        Returns: string;
      };
      create_variant: {
        Args: { p_master_id: string; p_name: string; p_reason: string; p_restaurant_id: string };
        Returns: Json;
      };
      critical_path: {
        Args: { p_version_id: string };
        Returns: {
          active_minutes: number;
          total_minutes: number;
        }[];
      };
      deactivate_top_category: {
        Args: {
          p_class: Database["recipes"]["Enums"]["category_class"];
          p_id: string;
          p_reason: string;
          p_target_id?: string;
        };
        Returns: number;
      };
      default_categories: {
        Args: Record<PropertyKey, never>;
        Returns: {
          category_class: Database["recipes"]["Enums"]["category_class"];
          code: string;
          name: string;
        }[];
      };
      first_invalid_line: {
        Args: { p_version_id: string };
        Returns: {
          item: string;
          line_order: number;
          why: string;
        }[];
      };
      freeze_base_quantities: { Args: { p_version_id: string }; Returns: undefined };
      install_default_categories: { Args: { p_group_id: string }; Returns: number };
      invalid_lines: {
        Args: { p_version_id: string };
        Returns: {
          ingredient_id: string;
          item: string;
          line_order: number;
          sub_recipe_id: string;
          why: string;
        }[];
      };
      issue_summary: {
        Args: { p_recipe_ids: string[] };
        Returns: {
          error_count: number;
          first_message: string;
          recipe_id: string;
          version_id: string;
        }[];
      };
      kitchen_card: { Args: { p_recipe_id: string }; Returns: Json };
      line_measure: {
        Args: {
          p_group_id: string;
          p_ingredient_id: string;
          p_item: string;
          p_line: Json;
          p_n: number;
          p_quantity: number;
          p_unit_id: string;
          p_version_id: string;
        };
        Returns: Record<string, unknown>;
      };
      link_list_pair: {
        Args: {
          p_group_id: string;
          p_id: string;
          p_insert: boolean;
          p_list: Database["catalog"]["Enums"]["settings_list"];
          p_old_id: string;
          p_old_text: string;
          p_text: string;
        };
        Returns: Record<string, unknown>;
      };
      link_lists_from_text: { Args: { p_group_id: string }; Returns: undefined };
      lock_sub_graph: { Args: { p_group_id: string }; Returns: undefined };
      map_legacy_categories: {
        Args: { p_equivalences?: Json; p_group_id: string };
        Returns: number;
      };
      measure_count_for: {
        Args: {
          p_content: number;
          p_content_unit_id: string;
          p_ingredient_id: string;
          p_quantity: number;
          p_unit_id: string;
        };
        Returns: number;
      };
      media_recipe_id: { Args: { p_name: string }; Returns: string };
      new_version: { Args: { p_reason: string; p_recipe_id: string }; Returns: Json };
      notify_recipe_changed: {
        Args: { p_approver: string; p_version_id: string };
        Returns: undefined;
      };
      open_draft: {
        Args: { p_expected_updated_at: string; p_version_id: string };
        Returns: {
          approval_request_id: string | null;
          approved_by: string | null;
          brand_id: string | null;
          change_summary: string | null;
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          description: string | null;
          food_safety_category: Database["recipes"]["Enums"]["food_safety_category"] | null;
          group_id: string;
          id: string;
          portion_grams: number | null;
          portions: number | null;
          presentation_notes: string | null;
          previous_version_id: string | null;
          published_at: string | null;
          recipe_id: string;
          restaurant_id: string | null;
          review_requested_by: string | null;
          shelf_life_hours: number | null;
          status: Database["core"]["Enums"]["version_status"];
          storage_notes: string | null;
          target_yield_ratio: number | null;
          updated_at: string;
          updated_by: string | null;
          version_number: number;
          yield_quantity: number | null;
          yield_unit_id: string | null;
        };
        SetofOptions: {
          from: "*";
          to: "recipe_versions";
          isOneToOne: true;
          isSetofReturn: false;
        };
      };
      preview_code: {
        Args: { p_category_id: string; p_type: Database["recipes"]["Enums"]["recipe_type"] };
        Returns: string;
      };
      publish_issues: { Args: { p_version_id: string }; Returns: Json };
      raise_category_error: {
        Args: {
          p_class: Database["recipes"]["Enums"]["category_class"];
          p_constraint: string;
          p_message: string;
          p_state: string;
        };
        Returns: undefined;
      };
      raise_friendly: {
        Args: { p_constraint: string; p_message: string; p_state: string };
        Returns: undefined;
      };
      reaches: {
        Args: { p_from: string; p_only_published: boolean; p_target: string };
        Returns: boolean;
      };
      reactivate_top_category: {
        Args: {
          p_class: Database["recipes"]["Enums"]["category_class"];
          p_id: string;
          p_reason: string;
        };
        Returns: undefined;
      };
      recipe_usage: {
        Args: { p_recipe_id: string };
        Returns: {
          code: string;
          name: string;
          recipe_id: string;
          status: Database["core"]["Enums"]["version_status"];
          version_number: number;
        }[];
      };
      refresh_measures: { Args: { p_version_id: string }; Returns: undefined };
      remove_media: { Args: { p_media_id: string; p_reason: string }; Returns: Json };
      rename_category: {
        Args: { p_id: string; p_name: string; p_reason: string };
        Returns: undefined;
      };
      reopen_returned: { Args: { p_version_id: string }; Returns: undefined };
      request_review: { Args: { p_reason: string; p_version_id: string }; Returns: Json };
      require_applied: { Args: { p_res: Json }; Returns: undefined };
      save_draft: {
        Args: {
          p_data: Json;
          p_expected_updated_at?: string;
          p_reason: string;
          p_version_id: string;
        };
        Returns: Json;
      };
      save_sheet: {
        Args: {
          p_draft: Json;
          p_expected_updated_at: string;
          p_lines: Json;
          p_reason: string;
          p_recipe: Json;
          p_recipe_id: string;
          p_steps: Json;
          p_submit?: boolean;
          p_version_id: string;
        };
        Returns: Json;
      };
      save_top_category: {
        Args: {
          p_changes: Json;
          p_class: Database["recipes"]["Enums"]["category_class"];
          p_expected_stamp: string;
          p_id: string;
          p_reason: string;
        };
        Returns: Json;
      };
      scale_version: {
        Args: { p_mode: string; p_target: number; p_unit?: string; p_version_id: string };
        Returns: Json;
      };
      search_subrecipes: {
        Args: { p_limit?: number; p_query: string; p_recipe_id: string };
        Returns: {
          code: string;
          id: string;
          name: string;
          unit: string;
        }[];
      };
      set_assignment: {
        Args: {
          p_assigned: boolean;
          p_reason: string;
          p_recipe_id: string;
          p_restaurant_id: string;
        };
        Returns: Json;
      };
      set_components: {
        Args: {
          p_expected_updated_at?: string;
          p_lines: Json;
          p_reason: string;
          p_version_id: string;
        };
        Returns: Json;
      };
      set_steps: {
        Args: {
          p_expected_updated_at?: string;
          p_reason: string;
          p_steps: Json;
          p_version_id: string;
        };
        Returns: Json;
      };
      share_measures: { Args: { p_group_id: string }; Returns: undefined };
      sub_depth: { Args: { p_recipe_id: string }; Returns: number };
      sub_height: { Args: { p_recipe_id: string }; Returns: number };
      sub_in_scope: { Args: { p_parent: string; p_sub: string }; Returns: boolean };
      today: { Args: Record<PropertyKey, never>; Returns: string };
      top_category_group: {
        Args: { p_class: Database["recipes"]["Enums"]["category_class"]; p_id: string };
        Returns: string;
      };
      top_category_sheet: {
        Args: { p_class: Database["recipes"]["Enums"]["category_class"]; p_id: string };
        Returns: Json;
      };
      unit_to_base: { Args: { p_unit_id: string }; Returns: number };
      update_recipe: { Args: { p_changes: Json; p_id: string; p_reason: string }; Returns: Json };
      variant_diff: {
        Args: { p_variant_id: string };
        Returns: {
          basis: Database["recipes"]["Enums"]["quantity_basis"];
          change: string;
          ingredient: string;
          new_quantity: number;
          old_quantity: number;
          unit: string;
        }[];
      };
      version_allergens: {
        Args: { p_version_id: string };
        Returns: {
          allergen_id: string;
          code: string;
          name: string;
          status: string;
        }[];
      };
      version_diff: {
        Args: { p_version_id: string };
        Returns: {
          basis: Database["recipes"]["Enums"]["quantity_basis"];
          change: string;
          ingredient: string;
          new_quantity: number;
          old_quantity: number;
          unit: string;
        }[];
      };
      version_errors: {
        Args: { p_version_id: string };
        Returns: {
          fix: string;
          ingredient_id: string;
          item: string;
          kind: string;
          line_order: number;
          message: string;
          ord: number;
          sub_recipe_id: string;
        }[];
      };
      version_measure_diff: {
        Args: { p_version_id: string };
        Returns: {
          ingredient: string;
          new_measures: string;
          old_measures: string;
        }[];
      };
      viewable_recipe_ids: { Args: Record<PropertyKey, never>; Returns: string[] };
      visible_media_paths: { Args: Record<PropertyKey, never>; Returns: string[] };
      visible_version_ids: { Args: Record<PropertyKey, never>; Returns: string[] };
      withdraw_review: { Args: { p_reason: string; p_version_id: string }; Returns: Json };
      workable_recipe_ids: { Args: Record<PropertyKey, never>; Returns: string[] };
    };
    Enums: {
      category_class: "purchase" | "subrecipe" | "menu";
      food_safety_category:
        "poultry" | "ground_meat" | "pork" | "fish" | "egg" | "filling" | "vegetable" | "other";
      media_kind:
        | "final_product"
        | "plating"
        | "raw_material"
        | "step"
        | "critical_point"
        | "correct_example"
        | "incorrect_example";
      quantity_basis: "purchase" | "clean" | "cooked" | "finished";
      recipe_scope: "group" | "brand" | "restaurant";
      recipe_type: "preparation" | "dish" | "unit_component";
      step_kind:
        | "preparation"
        | "cooking"
        | "resting"
        | "fermentation"
        | "cooling"
        | "regeneration"
        | "plating"
        | "other";
    };
    CompositeTypes: {
      [_ in never]: never;
    };
  };
  sales: {
    Tables: {
      pos_channel_map: {
        Row: {
          channel_id: string | null;
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          group_id: string;
          id: string;
          source: Database["sales"]["Enums"]["pos_source"];
          type_name: string;
          updated_at: string;
          updated_by: string | null;
        };
        ComputedFields: never;
        Insert: {
          channel_id?: string | null;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id: string;
          id?: string;
          source: Database["sales"]["Enums"]["pos_source"];
          type_name: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Update: {
          channel_id?: string | null;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id?: string;
          id?: string;
          source?: Database["sales"]["Enums"]["pos_source"];
          type_name?: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Relationships: [];
      };
      pos_fiscal_docs: {
        Row: {
          applied_at: string | null;
          apply_result: string | null;
          cae: string | null;
          cae_date: string | null;
          created_at: string;
          currency: string;
          doc_type: string;
          group_id: string;
          id: string;
          invoice_ref: string;
          is_credit_note: boolean | null;
          issued_at: string;
          net_amount: number | null;
          raw_payload_id: string;
          restaurant_id: string;
          shift_ref: string | null;
          store_id: string;
          ticket_ref: string | null;
          total_amount: number;
          updated_at: string;
          uploaded_at: string | null;
          vat_amount: number | null;
        };
        ComputedFields: never;
        Insert: {
          applied_at?: string | null;
          apply_result?: string | null;
          cae?: string | null;
          cae_date?: string | null;
          created_at?: string;
          currency?: string;
          doc_type: string;
          group_id: string;
          id?: string;
          invoice_ref: string;
          is_credit_note?: never;
          issued_at: string;
          net_amount?: number | null;
          raw_payload_id: string;
          restaurant_id: string;
          shift_ref?: string | null;
          store_id: string;
          ticket_ref?: string | null;
          total_amount: number;
          updated_at?: string;
          uploaded_at?: string | null;
          vat_amount?: number | null;
        };
        Update: {
          applied_at?: string | null;
          apply_result?: string | null;
          cae?: string | null;
          cae_date?: string | null;
          created_at?: string;
          currency?: string;
          doc_type?: string;
          group_id?: string;
          id?: string;
          invoice_ref?: string;
          is_credit_note?: never;
          issued_at?: string;
          net_amount?: number | null;
          raw_payload_id?: string;
          restaurant_id?: string;
          shift_ref?: string | null;
          store_id?: string;
          ticket_ref?: string | null;
          total_amount?: number;
          updated_at?: string;
          uploaded_at?: string | null;
          vat_amount?: number | null;
        };
        Relationships: [
          {
            foreignKeyName: "pos_fiscal_docs_raw_payload_id_fkey";
            columns: ["raw_payload_id"];
            isOneToOne: false;
            referencedRelation: "pos_raw_payloads";
            referencedColumns: ["id"];
          },
          {
            foreignKeyName: "pos_fiscal_docs_store_fkey";
            columns: ["store_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "pos_stores";
            referencedColumns: ["id", "group_id"];
          },
        ];
      };
      pos_mappings: {
        Row: {
          confirmed_at: string;
          confirmed_pos_name: string;
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          factor: number;
          group_id: string;
          id: string;
          is_active: boolean;
          menu_item_id: string;
          pos_product_id: string;
          restaurant_id: string;
          updated_at: string;
          updated_by: string | null;
        };
        ComputedFields: never;
        Insert: {
          confirmed_at?: string;
          confirmed_pos_name: string;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          factor?: number;
          group_id: string;
          id?: string;
          is_active?: boolean;
          menu_item_id: string;
          pos_product_id: string;
          restaurant_id: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Update: {
          confirmed_at?: string;
          confirmed_pos_name?: string;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          factor?: number;
          group_id?: string;
          id?: string;
          is_active?: boolean;
          menu_item_id?: string;
          pos_product_id?: string;
          restaurant_id?: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Relationships: [
          {
            foreignKeyName: "pos_mappings_product_fkey";
            columns: ["pos_product_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "pos_products";
            referencedColumns: ["id", "group_id"];
          },
        ];
      };
      pos_products: {
        Row: {
          currency: string;
          external_id: string;
          first_seen_at: string;
          group_id: string;
          id: string;
          in_catalog: boolean;
          is_enabled: boolean | null;
          last_seen_at: string;
          list_price: number | null;
          list_price_2: number | null;
          name_changed_at: string | null;
          name_seen_at: string | null;
          open_price: boolean | null;
          pos_category: string | null;
          pos_name: string;
          previous_name: string | null;
          raw_payload_id: string;
          restaurant_id: string;
          store_id: string;
        };
        ComputedFields: never;
        Insert: {
          currency?: string;
          external_id: string;
          first_seen_at?: string;
          group_id: string;
          id?: string;
          in_catalog?: boolean;
          is_enabled?: boolean | null;
          last_seen_at?: string;
          list_price?: number | null;
          list_price_2?: number | null;
          name_changed_at?: string | null;
          name_seen_at?: string | null;
          open_price?: boolean | null;
          pos_category?: string | null;
          pos_name: string;
          previous_name?: string | null;
          raw_payload_id: string;
          restaurant_id: string;
          store_id: string;
        };
        Update: {
          currency?: string;
          external_id?: string;
          first_seen_at?: string;
          group_id?: string;
          id?: string;
          in_catalog?: boolean;
          is_enabled?: boolean | null;
          last_seen_at?: string;
          list_price?: number | null;
          list_price_2?: number | null;
          name_changed_at?: string | null;
          name_seen_at?: string | null;
          open_price?: boolean | null;
          pos_category?: string | null;
          pos_name?: string;
          previous_name?: string | null;
          raw_payload_id?: string;
          restaurant_id?: string;
          store_id?: string;
        };
        Relationships: [
          {
            foreignKeyName: "pos_products_raw_payload_id_fkey";
            columns: ["raw_payload_id"];
            isOneToOne: false;
            referencedRelation: "pos_raw_payloads";
            referencedColumns: ["id"];
          },
          {
            foreignKeyName: "pos_products_store_fkey";
            columns: ["store_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "pos_stores";
            referencedColumns: ["id", "group_id"];
          },
        ];
      };
      pos_raw_payloads: {
        Row: {
          group_id: string;
          id: string;
          payload: NonNullable<Json>;
          received_at: string;
          requested_date: string | null;
          row_count: number;
          shift_ref: string | null;
          store_id: string;
          sync_request_id: string;
          table_name: Database["sales"]["Enums"]["pos_table"];
        };
        ComputedFields: never;
        Insert: {
          group_id: string;
          id?: string;
          payload: NonNullable<Json>;
          received_at?: string;
          requested_date?: string | null;
          row_count: number;
          shift_ref?: string | null;
          store_id: string;
          sync_request_id: string;
          table_name: Database["sales"]["Enums"]["pos_table"];
        };
        Update: {
          group_id?: string;
          id?: string;
          payload?: NonNullable<Json>;
          received_at?: string;
          requested_date?: string | null;
          row_count?: number;
          shift_ref?: string | null;
          store_id?: string;
          sync_request_id?: string;
          table_name?: Database["sales"]["Enums"]["pos_table"];
        };
        Relationships: [
          {
            foreignKeyName: "pos_raw_payloads_store_fkey";
            columns: ["store_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "pos_stores";
            referencedColumns: ["id", "group_id"];
          },
          {
            foreignKeyName: "pos_raw_payloads_sync_request_id_fkey";
            columns: ["sync_request_id"];
            isOneToOne: false;
            referencedRelation: "pos_sync_requests";
            referencedColumns: ["id"];
          },
        ];
      };
      pos_request_log: {
        Row: {
          id: string;
          request_id: string | null;
          requested_at: string;
          source: Database["sales"]["Enums"]["pos_source"];
        };
        ComputedFields: never;
        Insert: {
          id?: string;
          request_id?: string | null;
          requested_at?: string;
          source: Database["sales"]["Enums"]["pos_source"];
        };
        Update: {
          id?: string;
          request_id?: string | null;
          requested_at?: string;
          source?: Database["sales"]["Enums"]["pos_source"];
        };
        Relationships: [
          {
            foreignKeyName: "pos_request_log_request_id_fkey";
            columns: ["request_id"];
            isOneToOne: false;
            referencedRelation: "pos_sync_requests";
            referencedColumns: ["id"];
          },
        ];
      };
      pos_shifts: {
        Row: {
          check_status: string;
          checked_at: string | null;
          closed_at: string | null;
          created_at: string;
          currency: string;
          external_id: string;
          group_id: string;
          id: string;
          opened_at: string | null;
          raw_payload_id: string;
          report_covers: number | null;
          report_total_amount: number | null;
          restaurant_id: string;
          store_id: string;
          tickets_total_amount: number | null;
          updated_at: string;
          uploaded_at: string | null;
        };
        ComputedFields: never;
        Insert: {
          check_status?: string;
          checked_at?: string | null;
          closed_at?: string | null;
          created_at?: string;
          currency?: string;
          external_id: string;
          group_id: string;
          id?: string;
          opened_at?: string | null;
          raw_payload_id: string;
          report_covers?: number | null;
          report_total_amount?: number | null;
          restaurant_id: string;
          store_id: string;
          tickets_total_amount?: number | null;
          updated_at?: string;
          uploaded_at?: string | null;
        };
        Update: {
          check_status?: string;
          checked_at?: string | null;
          closed_at?: string | null;
          created_at?: string;
          currency?: string;
          external_id?: string;
          group_id?: string;
          id?: string;
          opened_at?: string | null;
          raw_payload_id?: string;
          report_covers?: number | null;
          report_total_amount?: number | null;
          restaurant_id?: string;
          store_id?: string;
          tickets_total_amount?: number | null;
          updated_at?: string;
          uploaded_at?: string | null;
        };
        Relationships: [
          {
            foreignKeyName: "pos_shifts_raw_payload_id_fkey";
            columns: ["raw_payload_id"];
            isOneToOne: false;
            referencedRelation: "pos_raw_payloads";
            referencedColumns: ["id"];
          },
          {
            foreignKeyName: "pos_shifts_store_fkey";
            columns: ["store_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "pos_stores";
            referencedColumns: ["id", "group_id"];
          },
        ];
      };
      pos_stores: {
        Row: {
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          group_id: string;
          id: string;
          is_active: boolean;
          restaurant_id: string;
          source: Database["sales"]["Enums"]["pos_source"];
          stale_notified_at: string | null;
          store_code: string;
          updated_at: string;
          updated_by: string | null;
        };
        ComputedFields: never;
        Insert: {
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id: string;
          id?: string;
          is_active?: boolean;
          restaurant_id: string;
          source?: Database["sales"]["Enums"]["pos_source"];
          stale_notified_at?: string | null;
          store_code: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Update: {
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id?: string;
          id?: string;
          is_active?: boolean;
          restaurant_id?: string;
          source?: Database["sales"]["Enums"]["pos_source"];
          stale_notified_at?: string | null;
          store_code?: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Relationships: [];
      };
      pos_sync_requests: {
        Row: {
          attempts: number;
          created_at: string;
          error_message: string | null;
          finished_at: string | null;
          group_id: string;
          http_status: number | null;
          id: string;
          next_attempt_at: string;
          priority: number;
          requested_date: string | null;
          restaurant_id: string;
          row_count: number | null;
          shift_ref: string | null;
          skipped_count: number | null;
          started_at: string | null;
          status: Database["sales"]["Enums"]["sync_status"];
          store_id: string;
          table_name: Database["sales"]["Enums"]["pos_table"];
        };
        ComputedFields: never;
        Insert: {
          attempts?: number;
          created_at?: string;
          error_message?: string | null;
          finished_at?: string | null;
          group_id: string;
          http_status?: number | null;
          id?: string;
          next_attempt_at?: string;
          priority?: number;
          requested_date?: string | null;
          restaurant_id: string;
          row_count?: number | null;
          shift_ref?: string | null;
          skipped_count?: number | null;
          started_at?: string | null;
          status?: Database["sales"]["Enums"]["sync_status"];
          store_id: string;
          table_name: Database["sales"]["Enums"]["pos_table"];
        };
        Update: {
          attempts?: number;
          created_at?: string;
          error_message?: string | null;
          finished_at?: string | null;
          group_id?: string;
          http_status?: number | null;
          id?: string;
          next_attempt_at?: string;
          priority?: number;
          requested_date?: string | null;
          restaurant_id?: string;
          row_count?: number | null;
          shift_ref?: string | null;
          skipped_count?: number | null;
          started_at?: string | null;
          status?: Database["sales"]["Enums"]["sync_status"];
          store_id?: string;
          table_name?: Database["sales"]["Enums"]["pos_table"];
        };
        Relationships: [
          {
            foreignKeyName: "pos_sync_requests_store_fkey";
            columns: ["store_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "pos_stores";
            referencedColumns: ["id", "group_id"];
          },
        ];
      };
      pos_ticket_lines: {
        Row: {
          charged_amount: number;
          created_at: string;
          currency: string;
          external_id: string;
          fiscal_doc_id: string | null;
          group_id: string;
          head_ref: string | null;
          id: string;
          is_adjustment: boolean | null;
          ordered_at: string;
          pos_product_id: string;
          product_name: string | null;
          quantity: number;
          raw_payload_id: string | null;
          restaurant_id: string;
          shift_ref: string | null;
          store_id: string;
          ticket_ref: string;
          type_name: string | null;
          unit_amount: number;
          uploaded_at: string | null;
          voids_id: string | null;
        };
        ComputedFields: never;
        Insert: {
          charged_amount: number;
          created_at?: string;
          currency?: string;
          external_id: string;
          fiscal_doc_id?: string | null;
          group_id: string;
          head_ref?: string | null;
          id?: string;
          is_adjustment?: never;
          ordered_at: string;
          pos_product_id: string;
          product_name?: string | null;
          quantity: number;
          raw_payload_id?: string | null;
          restaurant_id: string;
          shift_ref?: string | null;
          store_id: string;
          ticket_ref: string;
          type_name?: string | null;
          unit_amount: number;
          uploaded_at?: string | null;
          voids_id?: string | null;
        };
        Update: {
          charged_amount?: number;
          created_at?: string;
          currency?: string;
          external_id?: string;
          fiscal_doc_id?: string | null;
          group_id?: string;
          head_ref?: string | null;
          id?: string;
          is_adjustment?: never;
          ordered_at?: string;
          pos_product_id?: string;
          product_name?: string | null;
          quantity?: number;
          raw_payload_id?: string | null;
          restaurant_id?: string;
          shift_ref?: string | null;
          store_id?: string;
          ticket_ref?: string;
          type_name?: string | null;
          unit_amount?: number;
          uploaded_at?: string | null;
          voids_id?: string | null;
        };
        Relationships: [
          {
            foreignKeyName: "pos_ticket_lines_fiscal_fkey";
            columns: ["fiscal_doc_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "pos_fiscal_docs";
            referencedColumns: ["id", "group_id"];
          },
          {
            foreignKeyName: "pos_ticket_lines_product_fkey";
            columns: ["pos_product_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "pos_products";
            referencedColumns: ["id", "group_id"];
          },
          {
            foreignKeyName: "pos_ticket_lines_raw_payload_id_fkey";
            columns: ["raw_payload_id"];
            isOneToOne: false;
            referencedRelation: "pos_raw_payloads";
            referencedColumns: ["id"];
          },
          {
            foreignKeyName: "pos_ticket_lines_store_fkey";
            columns: ["store_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "pos_stores";
            referencedColumns: ["id", "group_id"];
          },
          {
            foreignKeyName: "pos_ticket_lines_voids_id_fkey";
            columns: ["voids_id"];
            isOneToOne: false;
            referencedRelation: "pos_ticket_lines";
            referencedColumns: ["id"];
          },
        ];
      };
      pos_tickets: {
        Row: {
          channel_id: string | null;
          covers: number | null;
          created_at: string;
          currency: string;
          external_id: string;
          group_id: string;
          id: string;
          invoice_ref: string | null;
          raw_payload_id: string;
          restaurant_id: string;
          shift_ref: string | null;
          store_id: string;
          table_label: string | null;
          ticket_at: string;
          total_amount: number | null;
          type_name: string | null;
          updated_at: string;
          uploaded_at: string | null;
        };
        ComputedFields: never;
        Insert: {
          channel_id?: string | null;
          covers?: number | null;
          created_at?: string;
          currency?: string;
          external_id: string;
          group_id: string;
          id?: string;
          invoice_ref?: string | null;
          raw_payload_id: string;
          restaurant_id: string;
          shift_ref?: string | null;
          store_id: string;
          table_label?: string | null;
          ticket_at: string;
          total_amount?: number | null;
          type_name?: string | null;
          updated_at?: string;
          uploaded_at?: string | null;
        };
        Update: {
          channel_id?: string | null;
          covers?: number | null;
          created_at?: string;
          currency?: string;
          external_id?: string;
          group_id?: string;
          id?: string;
          invoice_ref?: string | null;
          raw_payload_id?: string;
          restaurant_id?: string;
          shift_ref?: string | null;
          store_id?: string;
          table_label?: string | null;
          ticket_at?: string;
          total_amount?: number | null;
          type_name?: string | null;
          updated_at?: string;
          uploaded_at?: string | null;
        };
        Relationships: [
          {
            foreignKeyName: "pos_tickets_raw_payload_id_fkey";
            columns: ["raw_payload_id"];
            isOneToOne: false;
            referencedRelation: "pos_raw_payloads";
            referencedColumns: ["id"];
          },
          {
            foreignKeyName: "pos_tickets_store_fkey";
            columns: ["store_id", "group_id"];
            isOneToOne: false;
            referencedRelation: "pos_stores";
            referencedColumns: ["id", "group_id"];
          },
        ];
      };
      sync_clocks: {
        Row: {
          daily_limit: number | null;
          last_request_at: string | null;
          source: Database["sales"]["Enums"]["pos_source"];
        };
        ComputedFields: never;
        Insert: {
          daily_limit?: number | null;
          last_request_at?: string | null;
          source: Database["sales"]["Enums"]["pos_source"];
        };
        Update: {
          daily_limit?: number | null;
          last_request_at?: string | null;
          source?: Database["sales"]["Enums"]["pos_source"];
        };
        Relationships: [];
      };
      sync_settings: {
        Row: {
          created_at: string;
          created_by: string | null;
          day_every_hours: number;
          deleted_at: string | null;
          deleted_by: string | null;
          group_id: string;
          id: string;
          interval_seconds: number;
          stale_after_hours: number;
          updated_at: string;
          updated_by: string | null;
        };
        ComputedFields: never;
        Insert: {
          created_at?: string;
          created_by?: string | null;
          day_every_hours?: number;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id: string;
          id?: string;
          interval_seconds?: number;
          stale_after_hours?: number;
          updated_at?: string;
          updated_by?: string | null;
        };
        Update: {
          created_at?: string;
          created_by?: string | null;
          day_every_hours?: number;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id?: string;
          id?: string;
          interval_seconds?: number;
          stale_after_hours?: number;
          updated_at?: string;
          updated_by?: string | null;
        };
        Relationships: [];
      };
    };
    Views: {
      [_ in never]: never;
    };
    Functions: {
      apply_credit_notes: { Args: { p_store_id: string }; Returns: number };
      check_shifts: { Args: Record<PropertyKey, never>; Returns: number };
      check_stale: { Args: Record<PropertyKey, never>; Returns: number };
      check_unmapped: { Args: Record<PropertyKey, never>; Returns: number };
      coverage: { Args: { p_days?: number; p_restaurant_id: string }; Returns: Json };
      create_item_from_product: {
        Args: {
          p_display_name: string;
          p_list_value: number;
          p_pos_product_id: string;
          p_reason: string;
          p_recipe_id: string;
        };
        Returns: Json;
      };
      enqueue_sync: { Args: { p_group_id?: string; p_kind: string }; Returns: number };
      ensure_product: {
        Args: {
          p_category: string;
          p_code: string;
          p_from_catalog?: boolean;
          p_name: string;
          p_raw_id: string;
          p_seen_at: string;
          p_store: Omit<
            Database["sales"]["Tables"]["pos_stores"]["Row"],
            Database["sales"]["Tables"]["pos_stores"]["ComputedFields"]
          >;
        };
        Returns: string;
      };
      item_pos_products: {
        Args: { p_menu_item_id: string; p_restaurant_id: string };
        Returns: Json;
      };
      mapping_recipients: { Args: { p_restaurant_id: string }; Returns: string[] };
      next_sync_request: { Args: Record<PropertyKey, never>; Returns: Json };
      night_reserve: {
        Args: { p_source: Database["sales"]["Enums"]["pos_source"] };
        Returns: number;
      };
      normalize: { Args: { p_raw_id: string }; Returns: number };
      normalize_fiscal: { Args: { p_raw_id: string }; Returns: number };
      normalize_lines: { Args: { p_raw_id: string }; Returns: number };
      normalize_products: { Args: { p_raw_id: string }; Returns: number };
      normalize_shifts: { Args: { p_raw_id: string }; Returns: number };
      normalize_tickets: { Args: { p_raw_id: string }; Returns: number };
      notify: {
        Args: {
          p_body: string;
          p_kind: Database["core"]["Enums"]["notification_kind"];
          p_mail: boolean;
          p_restaurant_id: string;
          p_source_id: string;
          p_title: string;
        };
        Returns: number;
      };
      payload_rows: {
        Args: { p_payload: Json; p_table: Database["sales"]["Enums"]["pos_table"] };
        Returns: Json;
      };
      recheck_renamed: { Args: { p_store_id: string }; Returns: undefined };
      recipients: { Args: { p_restaurant_id: string }; Returns: string[] };
      record_sync_result: {
        Args: {
          p_error?: string;
          p_http_status?: number;
          p_id: string;
          p_payload?: Json;
          p_result: string;
        };
        Returns: Json;
      };
      reprocess_raw: { Args: { p_raw_id: string }; Returns: number };
      save_mappings: {
        Args: { p_changes: Json; p_reason: string; p_restaurant_id: string };
        Returns: Json;
      };
      save_sync_settings: {
        Args: { p_changes: Json; p_group_id: string; p_reason: string };
        Returns: Json;
      };
      sync_overview: { Args: { p_group_id: string }; Returns: Json };
      tidy_queue: { Args: Record<PropertyKey, never>; Returns: number };
      today: { Args: Record<PropertyKey, never>; Returns: string };
      trigger_sync: { Args: Record<PropertyKey, never>; Returns: boolean };
      unmapped_products: { Args: { p_restaurant_id: string }; Returns: Json };
    };
    Enums: {
      pos_source: "taptapchef" | "file";
      pos_table: "turnos" | "tickets" | "ventas" | "fiscales" | "cobros" | "productosweb";
      sync_status: "queued" | "running" | "done" | "failed";
    };
    CompositeTypes: {
      [_ in never]: never;
    };
  };
  workflow: {
    Tables: {
      approval_comments: {
        Row: {
          author_id: string;
          body: string;
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          group_id: string;
          id: string;
          request_id: string;
          updated_at: string;
          updated_by: string | null;
        };
        ComputedFields: never;
        Insert: {
          author_id: string;
          body: string;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id: string;
          id?: string;
          request_id: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Update: {
          author_id?: string;
          body?: string;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          group_id?: string;
          id?: string;
          request_id?: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Relationships: [
          {
            foreignKeyName: "approval_comments_request_id_fkey";
            columns: ["request_id"];
            isOneToOne: false;
            referencedRelation: "approval_requests";
            referencedColumns: ["id"];
          },
        ];
      };
      approval_decisions: {
        Row: {
          comment: string | null;
          created_at: string;
          created_by: string | null;
          decided_at: string;
          decided_by: string;
          decision: Database["workflow"]["Enums"]["decision"];
          deleted_at: string | null;
          deleted_by: string | null;
          id: string;
          request_id: string;
          updated_at: string;
          updated_by: string | null;
        };
        ComputedFields: never;
        Insert: {
          comment?: string | null;
          created_at?: string;
          created_by?: string | null;
          decided_at?: string;
          decided_by: string;
          decision: Database["workflow"]["Enums"]["decision"];
          deleted_at?: string | null;
          deleted_by?: string | null;
          id?: string;
          request_id: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Update: {
          comment?: string | null;
          created_at?: string;
          created_by?: string | null;
          decided_at?: string;
          decided_by?: string;
          decision?: Database["workflow"]["Enums"]["decision"];
          deleted_at?: string | null;
          deleted_by?: string | null;
          id?: string;
          request_id?: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Relationships: [
          {
            foreignKeyName: "approval_decisions_request_id_fkey";
            columns: ["request_id"];
            isOneToOne: false;
            referencedRelation: "approval_requests";
            referencedColumns: ["id"];
          },
        ];
      };
      approval_requests: {
        Row: {
          brand_id: string | null;
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          entity_id: string | null;
          entity_table: string | null;
          group_id: string;
          id: string;
          previous_values: Json | null;
          proposed_changes: NonNullable<Json>;
          reason: string;
          requested_at: string;
          requested_by: string;
          resolution_comment: string | null;
          resolved_at: string | null;
          resolved_by: string | null;
          restaurant_id: string | null;
          status: Database["workflow"]["Enums"]["request_status"];
          subject_user_id: string | null;
          updated_at: string;
          updated_by: string | null;
          workflow_id: string;
        };
        ComputedFields: never;
        Insert: {
          brand_id?: string | null;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          entity_id?: string | null;
          entity_table?: string | null;
          group_id: string;
          id?: string;
          previous_values?: Json | null;
          proposed_changes: NonNullable<Json>;
          reason: string;
          requested_at?: string;
          requested_by: string;
          resolution_comment?: string | null;
          resolved_at?: string | null;
          resolved_by?: string | null;
          restaurant_id?: string | null;
          status?: Database["workflow"]["Enums"]["request_status"];
          subject_user_id?: string | null;
          updated_at?: string;
          updated_by?: string | null;
          workflow_id: string;
        };
        Update: {
          brand_id?: string | null;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          entity_id?: string | null;
          entity_table?: string | null;
          group_id?: string;
          id?: string;
          previous_values?: Json | null;
          proposed_changes?: NonNullable<Json>;
          reason?: string;
          requested_at?: string;
          requested_by?: string;
          resolution_comment?: string | null;
          resolved_at?: string | null;
          resolved_by?: string | null;
          restaurant_id?: string | null;
          status?: Database["workflow"]["Enums"]["request_status"];
          subject_user_id?: string | null;
          updated_at?: string;
          updated_by?: string | null;
          workflow_id?: string;
        };
        Relationships: [
          {
            foreignKeyName: "approval_requests_workflow_id_fkey";
            columns: ["workflow_id"];
            isOneToOne: false;
            referencedRelation: "approval_workflows";
            referencedColumns: ["id"];
          },
        ];
      };
      approval_workflows: {
        Row: {
          allow_self_approval: boolean;
          apply_function: unknown;
          approver_role_codes: string[] | null;
          code: string;
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          description: string | null;
          entity_table: string | null;
          id: string;
          is_active: boolean;
          min_approvers: number;
          name: string;
          required_permission: string;
          updated_at: string;
          updated_by: string | null;
        };
        ComputedFields: never;
        Insert: {
          allow_self_approval?: boolean;
          apply_function: unknown;
          approver_role_codes?: string[] | null;
          code: string;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          description?: string | null;
          entity_table?: string | null;
          id?: string;
          is_active?: boolean;
          min_approvers?: number;
          name: string;
          required_permission?: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Update: {
          allow_self_approval?: boolean;
          apply_function?: unknown;
          approver_role_codes?: string[] | null;
          code?: string;
          created_at?: string;
          created_by?: string | null;
          deleted_at?: string | null;
          deleted_by?: string | null;
          description?: string | null;
          entity_table?: string | null;
          id?: string;
          is_active?: boolean;
          min_approvers?: number;
          name?: string;
          required_permission?: string;
          updated_at?: string;
          updated_by?: string | null;
        };
        Relationships: [];
      };
    };
    Views: {
      [_ in never]: never;
    };
    Functions: {
      approved_request: {
        Args: { p_request_id: string };
        Returns: {
          brand_id: string | null;
          created_at: string;
          created_by: string | null;
          deleted_at: string | null;
          deleted_by: string | null;
          entity_id: string | null;
          entity_table: string | null;
          group_id: string;
          id: string;
          previous_values: Json | null;
          proposed_changes: NonNullable<Json>;
          reason: string;
          requested_at: string;
          requested_by: string;
          resolution_comment: string | null;
          resolved_at: string | null;
          resolved_by: string | null;
          restaurant_id: string | null;
          status: Database["workflow"]["Enums"]["request_status"];
          subject_user_id: string | null;
          updated_at: string;
          updated_by: string | null;
          workflow_id: string;
        };
        SetofOptions: {
          from: "*";
          to: "approval_requests";
          isOneToOne: true;
          isSetofReturn: false;
        };
      };
      can_see_amounts: {
        Args: {
          p_brand_id: string;
          p_group_id: string;
          p_restaurant_id: string;
          p_workflow_code: string;
        };
        Returns: boolean;
      };
      cancel_request: { Args: { p_reason: string; p_request_id: string }; Returns: Json };
      cannot_apply: { Args: { p_why: string }; Returns: undefined };
      comment_approval: { Args: { p_body: string; p_request_id: string }; Returns: Json };
      decide_approval: {
        Args: { p_comment?: string; p_decision: string; p_request_id: string };
        Returns: Json;
      };
      decision_blocker: { Args: { p_request_id: string }; Returns: string };
      inbox: {
        Args: {
          p_before_created_at?: string;
          p_before_id?: string;
          p_limit?: number;
          p_pending?: boolean;
        };
        Returns: {
          can_decide: boolean;
          entity_table: string;
          id: string;
          place_name: string;
          previous_values: Json;
          proposed_changes: Json;
          reason: string;
          requested_at: string;
          requested_by_name: string;
          resolution_comment: string;
          resolved_at: string;
          resolved_by_name: string;
          status: Database["workflow"]["Enums"]["request_status"];
          summary: string;
          workflow_code: string;
          workflow_name: string;
        }[];
      };
      request_approval: {
        Args: {
          p_brand_id: string;
          p_entity_id: string;
          p_group_id: string;
          p_previous_values: Json;
          p_proposed_changes: Json;
          p_reason: string;
          p_restaurant_id: string;
          p_subject_user_id: string;
          p_workflow_code: string;
        };
        Returns: string;
      };
    };
    Enums: {
      decision: "approved" | "rejected";
      request_status: "pending" | "approved" | "rejected" | "cancelled";
    };
    CompositeTypes: {
      [_ in never]: never;
    };
  };
};

type DatabaseWithoutInternals = Omit<Database, "__InternalSupabase">;

type DefaultSchema = DatabaseWithoutInternals[Extract<keyof Database, "public">];

export type Tables<
  DefaultSchemaTableNameOrOptions extends
    | keyof (DefaultSchema["Tables"] & DefaultSchema["Views"])
    | { schema: keyof DatabaseWithoutInternals },
  TableName extends (DefaultSchemaTableNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals;
  }
    ? keyof (DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"] &
        DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Views"])
    : never) = never,
> = DefaultSchemaTableNameOrOptions extends { schema: keyof DatabaseWithoutInternals }
  ? (DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"] &
      DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Views"])[TableName] extends {
      Row: infer R;
    }
    ? R
    : never
  : DefaultSchemaTableNameOrOptions extends keyof (DefaultSchema["Tables"] & DefaultSchema["Views"])
    ? (DefaultSchema["Tables"] & DefaultSchema["Views"])[DefaultSchemaTableNameOrOptions] extends {
        Row: infer R;
      }
      ? R
      : never
    : never;

export type TablesInsert<
  DefaultSchemaTableNameOrOptions extends
    keyof DefaultSchema["Tables"] | { schema: keyof DatabaseWithoutInternals },
  TableName extends (DefaultSchemaTableNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals;
  }
    ? keyof DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"]
    : never) = never,
> = DefaultSchemaTableNameOrOptions extends { schema: keyof DatabaseWithoutInternals }
  ? DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"][TableName] extends {
      Insert: infer I;
    }
    ? I
    : never
  : DefaultSchemaTableNameOrOptions extends keyof DefaultSchema["Tables"]
    ? DefaultSchema["Tables"][DefaultSchemaTableNameOrOptions] extends {
        Insert: infer I;
      }
      ? I
      : never
    : never;

export type TablesUpdate<
  DefaultSchemaTableNameOrOptions extends
    keyof DefaultSchema["Tables"] | { schema: keyof DatabaseWithoutInternals },
  TableName extends (DefaultSchemaTableNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals;
  }
    ? keyof DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"]
    : never) = never,
> = DefaultSchemaTableNameOrOptions extends { schema: keyof DatabaseWithoutInternals }
  ? DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"][TableName] extends {
      Update: infer U;
    }
    ? U
    : never
  : DefaultSchemaTableNameOrOptions extends keyof DefaultSchema["Tables"]
    ? DefaultSchema["Tables"][DefaultSchemaTableNameOrOptions] extends {
        Update: infer U;
      }
      ? U
      : never
    : never;

export type Enums<
  DefaultSchemaEnumNameOrOptions extends
    keyof DefaultSchema["Enums"] | { schema: keyof DatabaseWithoutInternals },
  EnumName extends (DefaultSchemaEnumNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals;
  }
    ? keyof DatabaseWithoutInternals[DefaultSchemaEnumNameOrOptions["schema"]]["Enums"]
    : never) = never,
> = DefaultSchemaEnumNameOrOptions extends { schema: keyof DatabaseWithoutInternals }
  ? DatabaseWithoutInternals[DefaultSchemaEnumNameOrOptions["schema"]]["Enums"][EnumName]
  : DefaultSchemaEnumNameOrOptions extends keyof DefaultSchema["Enums"]
    ? DefaultSchema["Enums"][DefaultSchemaEnumNameOrOptions]
    : never;

export type CompositeTypes<
  PublicCompositeTypeNameOrOptions extends
    keyof DefaultSchema["CompositeTypes"] | { schema: keyof DatabaseWithoutInternals },
  CompositeTypeName extends (PublicCompositeTypeNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals;
  }
    ? keyof DatabaseWithoutInternals[PublicCompositeTypeNameOrOptions["schema"]]["CompositeTypes"]
    : never) = never,
> = PublicCompositeTypeNameOrOptions extends { schema: keyof DatabaseWithoutInternals }
  ? DatabaseWithoutInternals[PublicCompositeTypeNameOrOptions["schema"]]["CompositeTypes"][CompositeTypeName]
  : PublicCompositeTypeNameOrOptions extends keyof DefaultSchema["CompositeTypes"]
    ? DefaultSchema["CompositeTypes"][PublicCompositeTypeNameOrOptions]
    : never;

export const Constants = {
  audit: {
    Enums: {
      action: [
        "insert",
        "update",
        "soft_delete",
        "restore",
        "delete",
        "approve",
        "reject",
        "publish",
      ],
      change_origin: [
        "manual",
        "edge_function",
        "agent",
        "import",
        "integration",
        "seed",
        "maintenance",
        "auth",
      ],
      security_event_type: [
        "login_succeeded",
        "login_failed",
        "account_locked",
        "account_unlocked",
        "operation_denied",
        "account_disabled",
        "account_reactivated",
        "account_suspended",
        "account_unsuspended",
        "password_changed",
        "mfa_enrolled",
        "audit_exported",
        "report_exported",
        "sessions_closed",
        "kitchen_pin_set",
        "kitchen_pin_cleared",
        "kitchen_pin_failed",
        "kitchen_pin_locked",
        "kitchen_session_opened",
        "kitchen_device_registered",
        "kitchen_device_revoked",
        "kitchen_device_locked",
      ],
    },
  },
  catalog: {
    Enums: {
      allergen_status: ["contains", "may_contain", "free_verified"],
      category_icon: [
        "vegetable",
        "meat",
        "fish",
        "dairy",
        "flour",
        "oil",
        "herb",
        "pantry",
        "drink",
        "cleaning",
        "packaging",
        "preparation",
        "dish",
        "dessert",
      ],
      conversion_kind: ["density", "unit_weight"],
      data_source: [
        "manual",
        "excel_import",
        "measured",
        "supplier",
        "calculated",
        "estimated",
        "verified",
      ],
      dimension: ["mass", "volume", "count", "package"],
      settings_list: [
        "ingredient_categories",
        "recipe_categories",
        "sectors",
        "stations",
        "equipment",
        "measures",
        "units",
        "processes",
      ],
      yield_status: ["draft", "approved", "superseded"],
    },
  },
  core: {
    Enums: {
      account_status: ["active", "suspended", "deactivated"],
      actor_type: ["user", "service_account"],
      notification_kind: [
        "approval_requested",
        "recipe_changed",
        "recipe_cost_changed",
        "yield_deviation",
        "supplier_account_changed",
        "unmapped_article",
        "price_list_expired",
        "order_news",
        "receipt_report",
        "receipt_differences",
        "invoice_observed",
        "price_variation",
        "payment_due",
        "account_changed",
        "ingredient_created",
        "menu_alert",
        "menu_invoice_drift",
        "menu_weekly_report",
        "sales_sync_failed",
        "sales_stale",
        "sales_unknown_channel",
        "menu_published",
        "sales_mapping_missing",
        "menu_cover_margin_low",
        "menu_monthly_report",
        "approval_commented",
        "system_task_critical",
        "kitchen_alert",
      ],
      scope_type: ["group", "brand", "restaurant"],
      version_status: ["draft", "in_review", "approved", "published", "archived"],
    },
  },
  costing: {
    Enums: {
      cost_reliability: ["verified", "estimated", "stale", "incomplete"],
      cost_snapshot_reason: [
        "publish",
        "price_change",
        "yield_change",
        "assignment",
        "legal_entity_change",
        "restaurant_reopened",
        "daily",
        "month_end",
      ],
      price_document: ["invoice", "no_invoice"],
      price_source: ["manual", "test_value", "excel_import", "invoice"],
      scenario_override_kind: ["price", "yield", "quantity"],
      scenario_status: ["active", "archived"],
    },
  },
  imports: {
    Enums: {
      issue_severity: ["error", "warning"],
      job_status: [
        "uploaded",
        "staged",
        "validated",
        "ingredients_confirmed",
        "confirmed",
        "cancelled",
      ],
      row_action: ["create", "reuse", "skip", "error"],
      row_kind: ["ingredient", "preparation", "dish", "line"],
    },
  },
  inventory: {
    Enums: {
      movement_kind: ["purchase_receipt", "sale", "adjustment", "count"],
    },
  },
  menu: {
    Enums: {
      alert_kind: [
        "mapping_missing",
        "no_recipe",
        "no_price",
        "cost_drift",
        "food_cost_high",
        "margin_below_floor",
        "channel_unprofitable",
        "price_inconsistent",
        "discount_leak",
        "popularity_drop",
        "puzzle_low_exposure",
        "quadrant_change",
        "cover_margin_low",
        "theoretical_vs_actual",
        "stale_data",
        "pos_name_changed",
      ],
      alert_severity: ["red", "yellow", "info"],
      alert_status: ["open", "seen", "assigned", "snoozed", "resolved"],
      component_kind: ["base", "variant", "side", "modifier"],
      menu_item_status: ["active", "seasonal", "trial", "retired"],
      menu_tag: [
        "flagship",
        "traffic_builder",
        "margin_maker",
        "complement",
        "starter",
        "seasonal",
        "experimental",
        "retire_candidate",
      ],
      policy_level: ["group", "brand", "restaurant", "category", "item"],
    },
  },
  org: {
    Enums: {
      account_kind: ["cash", "bank", "card"],
      geo_status: ["found", "not_found"],
      gross_income_regime: ["multilateral", "local", "exempt"],
      income_tax_status: ["registered", "exempt", "not_subject"],
      legal_form: ["srl", "sa", "sas", "person"],
      mail_status: ["untested", "connected", "failing"],
      site_type: ["restaurant", "central_kitchen", "production_unit"],
      unit_status: ["active", "inactive"],
      vat_condition: ["registered", "monotax", "exempt"],
    },
  },
  production: {
    Enums: {
      alert_kind: [
        "temperature",
        "checklist_fail",
        "cooling",
        "overdue_reading",
        "incomplete_checklist",
        "batch_discarded",
        "pending_batches",
      ],
      answer_result: ["ok", "fail", "na"],
      batch_status: ["in_progress", "complete", "labeled", "discarded"],
      checklist_kind: ["opening_general", "opening_station", "closing"],
      cooling_stage: ["start", "stage1", "stage2"],
      discard_reason: ["temperature", "cooling", "expired", "accident", "quality", "other"],
      limit_direction: ["min", "max", "exact"],
      parameter: [
        "poultry_core",
        "ground_meat_core",
        "pork_core",
        "fish_core",
        "egg_core",
        "filling_core",
        "hot_holding",
        "fridge",
        "freezer",
        "reheating",
        "cooling_start",
        "cooling_stage1",
        "cooling_stage2",
        "cooling_stage1_hours",
        "cooling_stage2_hours",
        "cooling_reminder",
      ],
      reading_kind: ["cooking", "hot_holding", "fridge", "freezer", "reheating"],
      reading_state: ["ok", "warn", "critical", "no_limit"],
    },
  },
  public: {
    Enums: {},
  },
  purchasing: {
    Enums: {
      article_source: ["price_list", "invoice", "receipt"],
      authorization_kind: ["cae", "cai", "caea"],
      billing_mode: [
        "a",
        "b",
        "c",
        "invoice_remito",
        "remito_then_invoice",
        "non_fiscal",
        "handwritten_note",
      ],
      channel: ["whatsapp", "email", "supplier_portal"],
      doc_kind: [
        "price_list",
        "other",
        "receipt_original",
        "receipt_signed",
        "product_issue",
        "invoice_original",
        "credit_note",
        "payment_receipt",
      ],
      due_on_source: ["printed", "terms"],
      invoice_check_kind: [
        "quantity",
        "price",
        "mapping",
        "totals",
        "legal_entity",
        "order",
        "notes",
      ],
      invoice_class: [
        "invoice_a",
        "invoice_b",
        "invoice_c",
        "invoice_remito_a",
        "non_fiscal",
        "handwritten_note",
      ],
      invoice_line_class: [
        "product",
        "freight",
        "service",
        "rounding",
        "deposit",
        "free_of_charge",
      ],
      invoice_status: [
        "loaded",
        "in_control",
        "observed",
        "approved",
        "released",
        "paid",
        "cancelled",
      ],
      invoice_tax_kind: ["iibb", "vat_perception", "municipal", "other"],
      list_frequency: ["weekly", "biweekly", "monthly"],
      message_status: ["queued", "sent", "failed", "cancelled"],
      note_kind: ["credit", "debit", "discount"],
      paper_kind: [
        "invoice",
        "invoice_remito",
        "remito",
        "electronic_remito",
        "non_fiscal",
        "handwritten_note",
      ],
      payment_method: ["cash", "transfer", "check", "echeq", "card", "electronic_code"],
      payment_order_status: ["registered", "voided"],
      payment_status: ["to_confirm", "registered", "receipt_queued", "voided"],
      payment_terms: ["cash", "cash_on_delivery", "same_day_transfer", "account"],
      po_event_kind: ["news", "shortage", "delivery_change", "note", "cancelled"],
      po_status: [
        "draft",
        "pending_approval",
        "sent",
        "with_news",
        "partially_received",
        "received",
        "closed",
        "cancelled",
      ],
      price_list_status: ["received", "accepted", "replaced", "voided"],
      receipt_issue: ["missing", "extra", "different_product", "quality", "expired"],
      receipt_result: ["complete", "partial", "with_differences"],
      receipt_status: ["open", "closed"],
      unmapped_status: ["pending", "resolved", "discarded"],
    },
  },
  recipes: {
    Enums: {
      category_class: ["purchase", "subrecipe", "menu"],
      food_safety_category: [
        "poultry",
        "ground_meat",
        "pork",
        "fish",
        "egg",
        "filling",
        "vegetable",
        "other",
      ],
      media_kind: [
        "final_product",
        "plating",
        "raw_material",
        "step",
        "critical_point",
        "correct_example",
        "incorrect_example",
      ],
      quantity_basis: ["purchase", "clean", "cooked", "finished"],
      recipe_scope: ["group", "brand", "restaurant"],
      recipe_type: ["preparation", "dish", "unit_component"],
      step_kind: [
        "preparation",
        "cooking",
        "resting",
        "fermentation",
        "cooling",
        "regeneration",
        "plating",
        "other",
      ],
    },
  },
  sales: {
    Enums: {
      pos_source: ["taptapchef", "file"],
      pos_table: ["turnos", "tickets", "ventas", "fiscales", "cobros", "productosweb"],
      sync_status: ["queued", "running", "done", "failed"],
    },
  },
  workflow: {
    Enums: {
      decision: ["approved", "rejected"],
      request_status: ["pending", "approved", "rejected", "cancelled"],
    },
  },
} as const;
