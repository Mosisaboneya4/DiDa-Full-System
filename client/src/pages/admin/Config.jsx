import React, { useEffect, useState } from 'react';
import DashboardLayout from '../../components/DashboardLayout';
import { getConfig, updateConfig } from '../../api/admin';
import {
  Alert,
  Button,
  Card,
  CardHeader,
  Field,
  Input,
  LoadingState,
  Toggle,
} from '../../components/ui';

const Config = () => {
  const [config, setConfig] = useState(null);
  const [loading, setLoading] = useState(true);
  const [saving, setSaving] = useState(false);
  const [status, setStatus] = useState(null);

  useEffect(() => {
    const fetchConfig = async () => {
      try {
        const response = await getConfig();
        if (response.success) {
          setConfig(response.data);
        }
      } catch (error) {
        console.error('Failed to fetch config:', error);
        setStatus({ tone: 'error', message: 'Could not load the configuration.' });
      } finally {
        setLoading(false);
      }
    };

    fetchConfig();
  }, []);

  const handleSave = async (event) => {
    event.preventDefault();
    setSaving(true);
    setStatus(null);

    try {
      const response = await updateConfig(config);
      if (response.success) {
        setConfig(response.data);
        setStatus({ tone: 'success', message: 'Configuration saved successfully.' });
      }
    } catch (error) {
      console.error('Failed to update config:', error);
      setStatus({
        tone: 'error',
        message: error.response?.data?.message || 'Failed to update configuration.',
      });
    } finally {
      setSaving(false);
    }
  };

  return (
    <DashboardLayout
      eyebrow="Administration"
      title="System configuration"
      description="Platform identity, account limits, and NFC tap behaviour."
    >
      {loading ? (
        <LoadingState />
      ) : (
        <form onSubmit={handleSave} className="space-y-6">
          {status && <Alert tone={status.tone}>{status.message}</Alert>}

          <div className="grid grid-cols-1 gap-6 lg:grid-cols-3">
            <Card className="lg:col-span-2">
              <CardHeader
                title="General"
                description="Basic details shown across the platform."
              />
              <div className="grid grid-cols-1 gap-4 px-5 py-5 sm:grid-cols-2">
                <Field label="System name" htmlFor="systemName">
                  <Input
                    id="systemName"
                    type="text"
                    value={config?.systemName || ''}
                    onChange={(event) =>
                      setConfig({ ...config, systemName: event.target.value })
                    }
                  />
                </Field>
                <Field label="Version" htmlFor="version">
                  <Input
                    id="version"
                    type="text"
                    value={config?.version || ''}
                    onChange={(event) => setConfig({ ...config, version: event.target.value })}
                  />
                </Field>
                <Field
                  label="Maximum users"
                  htmlFor="maxUsers"
                  hint="Upper bound for passenger and staff accounts."
                >
                  <Input
                    id="maxUsers"
                    type="number"
                    min="0"
                    value={config?.maxUsers ?? 0}
                    onChange={(event) =>
                      setConfig({
                        ...config,
                        maxUsers: parseInt(event.target.value || '0', 10),
                      })
                    }
                  />
                </Field>
              </div>
            </Card>

            <Card className="h-fit">
              <CardHeader
                title="Operations"
                description="Controls that affect live fare collection."
              />
              <div className="space-y-5 px-5 py-5">
                <Field
                  label="Duplicate-tap cooldown"
                  htmlFor="duplicateTapCooldownMinutes"
                  hint='The same card tapped on the same bus within this window returns "Already paid" without charging. Set to 0 to disable.'
                >
                  <div className="relative">
                    <Input
                      id="duplicateTapCooldownMinutes"
                      type="number"
                      min="0"
                      step="1"
                      value={config?.duplicateTapCooldownMinutes ?? 2}
                      onChange={(event) =>
                        setConfig({
                          ...config,
                          duplicateTapCooldownMinutes: parseInt(event.target.value || '0', 10),
                        })
                      }
                      className="pr-20"
                    />
                    <span className="pointer-events-none absolute right-3 top-1/2 -translate-y-1/2 text-xs text-muted">
                      minutes
                    </span>
                  </div>
                </Field>

                <div className="border-t border-line pt-4">
                  <Toggle
                    checked={config?.maintenanceMode || false}
                    onChange={(checked) =>
                      setConfig({ ...config, maintenanceMode: checked })
                    }
                    label="Maintenance mode"
                    description="Temporarily pause new fare taps while the platform is serviced."
                  />
                </div>
              </div>
            </Card>
          </div>

          <div className="flex flex-wrap items-center justify-between gap-3 rounded-lg border border-line bg-surface px-4 py-3 shadow-sm">
            <p className="text-xs text-muted">
              Changes apply immediately to new driver taps.
            </p>
            <Button type="submit" disabled={saving}>
              {saving ? 'Saving...' : 'Save configuration'}
            </Button>
          </div>
        </form>
      )}
    </DashboardLayout>
  );
};

export default Config;
