import React from 'react';
import { useAuth } from '../context/AuthContext';
import { useTheme } from '../context/ThemeContext';
import DashboardLayout from './DashboardLayout';
import { Avatar, Badge, Button, Card, CardHeader, Field, Input } from './ui';
import { CheckIcon, LogOutIcon, MoonIcon, SunIcon } from './icons';

const roleLabels = {
  admin: 'Administrator',
  bus_operator: 'Bus operator',
  transport_authority: 'Transport authority',
};

const ProfilePage = () => {
  const { user, logout } = useAuth();
  const { theme, setTheme } = useTheme();
  const roleLabel = roleLabels[user?.role] || 'Console user';

  return (
    <DashboardLayout
      eyebrow="Account"
      title="Profile & settings"
      description="Your account details and console preferences."
    >
      <div className="grid grid-cols-1 gap-6 lg:grid-cols-3">
        <Card className="h-fit lg:col-span-1">
          <div className="flex flex-col items-center px-6 py-8 text-center">
            <Avatar name={user?.fullName} className="h-16 w-16 text-lg" />
            <h2 className="mt-4 text-base font-semibold text-ink">{user?.fullName}</h2>
            <p className="mt-0.5 text-sm text-muted">{user?.email}</p>
            <Badge tone="green" className="mt-3">
              {roleLabel}
            </Badge>
            <Button variant="secondary" className="mt-6 w-full" onClick={logout}>
              <LogOutIcon className="h-4 w-4" />
              Sign out
            </Button>
          </div>
        </Card>

        <div className="space-y-6 lg:col-span-2">
          <Card>
            <CardHeader
              title="Account details"
              description="Managed by the DiDa Transit administrator."
            />
            <div className="grid grid-cols-1 gap-4 px-5 py-5 sm:grid-cols-2">
              <Field label="Full name">
                <Input value={user?.fullName || ''} disabled readOnly />
              </Field>
              <Field label="Email address">
                <Input value={user?.email || ''} disabled readOnly />
              </Field>
              <Field label="Role">
                <Input value={roleLabel} disabled readOnly />
              </Field>
              <Field label="Account status">
                <Input value="Active" disabled readOnly />
              </Field>
            </div>
          </Card>

          <Card>
            <CardHeader
              title="Appearance"
              description="Choose how the console looks on this device."
            />
            <div className="grid grid-cols-1 gap-3 px-5 py-5 sm:grid-cols-2">
              <button
                type="button"
                onClick={() => setTheme('light')}
                className={`flex items-center gap-3 rounded-lg border p-3 text-left transition-colors ${
                  theme === 'light'
                    ? 'border-primary/50 bg-accent-soft'
                    : 'border-line bg-surface hover:bg-surface-2'
                }`}
              >
                <span className="flex h-9 w-9 items-center justify-center rounded-md border border-line bg-white text-slate-700">
                  <SunIcon className="h-4 w-4" />
                </span>
                <span className="min-w-0 flex-1">
                  <span className="block text-sm font-medium text-ink">Light</span>
                  <span className="block text-xs text-muted">Bright surfaces</span>
                </span>
                {theme === 'light' && <CheckIcon className="h-4 w-4 text-primary dark:text-accent" />}
              </button>

              <button
                type="button"
                onClick={() => setTheme('dark')}
                className={`flex items-center gap-3 rounded-lg border p-3 text-left transition-colors ${
                  theme === 'dark'
                    ? 'border-primary/50 bg-accent-soft'
                    : 'border-line bg-surface hover:bg-surface-2'
                }`}
              >
                <span className="flex h-9 w-9 items-center justify-center rounded-md border border-line bg-slate-900 text-slate-100">
                  <MoonIcon className="h-4 w-4" />
                </span>
                <span className="min-w-0 flex-1">
                  <span className="block text-sm font-medium text-ink">Dark</span>
                  <span className="block text-xs text-muted">Low-light workspace</span>
                </span>
                {theme === 'dark' && <CheckIcon className="h-4 w-4 text-primary dark:text-accent" />}
              </button>
            </div>
          </Card>
        </div>
      </div>
    </DashboardLayout>
  );
};

export default ProfilePage;
