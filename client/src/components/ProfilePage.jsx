import React, { useEffect, useState } from 'react';
import { useAuth } from '../context/AuthContext';
import { useTheme } from '../context/ThemeContext';
import DashboardLayout from './DashboardLayout';
import { getProfile, updateProfile } from '../api/profile';
import {
  Alert,
  Avatar,
  Badge,
  Button,
  Card,
  CardHeader,
  Field,
  Input,
  LoadingState,
} from './ui';
import { CheckIcon, LogOutIcon, MoonIcon, SunIcon } from './icons';

const roleLabels = {
  admin: 'Administrator',
  bus_operator: 'Bus operator',
  transport_authority: 'Transport authority',
};

const emptyForm = { fullName: '', email: '', phone: '' };

const ProfilePage = () => {
  const { user, logout, updateUser } = useAuth();
  const { theme, setTheme } = useTheme();
  const roleLabel = roleLabels[user?.role] || 'Console user';

  const [form, setForm] = useState(emptyForm);
  const [loading, setLoading] = useState(true);
  const [saving, setSaving] = useState(false);
  const [status, setStatus] = useState(null);

  useEffect(() => {
    let active = true;

    const loadProfile = async () => {
      try {
        const response = await getProfile(user?.role);
        if (!active) return;
        if (response.success) {
          const profile = response.data;
          setForm({
            fullName: profile.fullName || '',
            email: profile.email || '',
            phone: profile.phone || '',
          });
          updateUser({ ...user, ...profile });
        }
      } catch (error) {
        if (!active) return;
        console.error('Failed to fetch profile:', error);
        setForm({
          fullName: user?.fullName || '',
          email: user?.email || '',
          phone: user?.phone || '',
        });
        setStatus({
          tone: 'error',
          message:
            'Could not load your latest profile. You can still edit the fields below and save.',
        });
      } finally {
        if (active) setLoading(false);
      }
    };

    loadProfile();

    return () => {
      active = false;
    };
    // The profile endpoint only depends on the signed-in role.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [user?.role]);

  const handleChange = (field) => (event) => {
    setForm((current) => ({ ...current, [field]: event.target.value }));
  };

  const handleSubmit = async (event) => {
    event.preventDefault();
    setStatus(null);

    const fullName = form.fullName.trim();
    const email = form.email.trim();

    if (!fullName) {
      setStatus({ tone: 'error', message: 'Full name is required.' });
      return;
    }

    if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) {
      setStatus({ tone: 'error', message: 'Enter a valid email address.' });
      return;
    }

    setSaving(true);
    try {
      const response = await updateProfile(user?.role, {
        fullName,
        email,
        phone: form.phone.trim(),
      });

      if (!response.success) {
        throw new Error(response.message || 'Could not update your profile.');
      }

      setForm({
        fullName: response.data.fullName || '',
        email: response.data.email || '',
        phone: response.data.phone || '',
      });
      updateUser({ ...user, ...response.data });
      setStatus({ tone: 'success', message: 'Profile updated successfully.' });
    } catch (error) {
      setStatus({
        tone: 'error',
        message:
          error.response?.data?.message ||
          error.message ||
          'Could not update your profile.',
      });
    } finally {
      setSaving(false);
    }
  };

  return (
    <DashboardLayout
      eyebrow="Account"
      title="Profile & settings"
      description="Update your personal details and console preferences."
    >
      <div className="grid grid-cols-1 gap-6 lg:grid-cols-3">
        <Card className="h-fit lg:col-span-1">
          <div className="flex flex-col items-center px-6 py-8 text-center">
            <Avatar name={user?.fullName} className="h-16 w-16 text-lg" />
            <h2 className="mt-4 text-base font-semibold text-ink">{user?.fullName}</h2>
            <p className="mt-0.5 text-sm text-muted">{user?.email}</p>
            {user?.phone ? (
              <p className="mt-0.5 text-xs text-muted">{user.phone}</p>
            ) : null}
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
              description="Update your name, email, and phone number."
            />

            {loading ? (
              <LoadingState label="Loading profile..." />
            ) : (
              <form onSubmit={handleSubmit}>
                <div className="grid grid-cols-1 gap-4 px-5 py-5 sm:grid-cols-2">
                  <Field label="Full name" htmlFor="profile-full-name">
                    <Input
                      id="profile-full-name"
                      value={form.fullName}
                      onChange={handleChange('fullName')}
                      autoComplete="name"
                      required
                    />
                  </Field>
                  <Field label="Email address" htmlFor="profile-email">
                    <Input
                      id="profile-email"
                      type="email"
                      value={form.email}
                      onChange={handleChange('email')}
                      autoComplete="email"
                      required
                    />
                  </Field>
                  <Field label="Phone number" htmlFor="profile-phone">
                    <Input
                      id="profile-phone"
                      type="tel"
                      value={form.phone}
                      onChange={handleChange('phone')}
                      autoComplete="tel"
                      placeholder="+251 ..."
                    />
                  </Field>
                  <Field label="Role">
                    <Input value={roleLabel} disabled readOnly />
                  </Field>
                  <Field label="Account status">
                    <Input value="Active" disabled readOnly />
                  </Field>
                </div>

                {status ? (
                  <div className="px-5">
                    <Alert tone={status.tone}>{status.message}</Alert>
                  </div>
                ) : null}

                <div className="flex justify-end border-t border-line px-5 py-3.5">
                  <Button type="submit" disabled={saving}>
                    {saving ? 'Saving...' : 'Save changes'}
                  </Button>
                </div>
              </form>
            )}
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
