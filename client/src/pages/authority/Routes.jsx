import React, { useEffect, useState } from 'react';
import DashboardLayout from '../../components/DashboardLayout';
import { getRoutes, createRoute, updateRoute, deleteRoute } from '../../api/authority';
import {
  Alert,
  Badge,
  Button,
  Card,
  CardHeader,
  EmptyState,
  Field,
  Input,
  LoadingState,
  Modal,
  SearchInput,
  SortableTh,
  StatCard,
  Table,
  TableFilter,
  TableWrap,
  Td,
  Th,
  Tr,
} from '../../components/ui';
import {
  MapPinIcon,
  PencilIcon,
  PlusIcon,
  RouteIcon,
  TicketIcon,
  TrashIcon,
} from '../../components/icons';
import { sortRows, toggleSort } from '../../lib/table';

const money = (value) => `ETB ${Number(value || 0).toFixed(2)}`;

const emptyForm = {
  routeName: '',
  startStop: '',
  endStop: '',
  stops: '',
  fareAmount: '',
};

const Routes = () => {
  const [routes, setRoutes] = useState([]);
  const [loading, setLoading] = useState(true);
  const [query, setQuery] = useState('');
  const [showModal, setShowModal] = useState(false);
  const [editingRoute, setEditingRoute] = useState(null);
  const [formData, setFormData] = useState(emptyForm);
  const [saving, setSaving] = useState(false);
  const [modalError, setModalError] = useState('');
  const [status, setStatus] = useState(null);
  const [fareFilter, setFareFilter] = useState('all');
  const [sort, setSort] = useState({ key: 'routeName', direction: 'asc' });

  const fetchRoutes = async () => {
    try {
      const response = await getRoutes();
      if (response.success) {
        setRoutes(response.data);
      }
    } catch (error) {
      console.error('Failed to fetch routes:', error);
      setStatus({ tone: 'error', message: 'Could not load routes.' });
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    fetchRoutes();
  }, []);

  const openCreate = () => {
    setEditingRoute(null);
    setFormData(emptyForm);
    setModalError('');
    setShowModal(true);
  };

  const handleEdit = (route) => {
    setEditingRoute(route);
    setFormData({
      routeName: route.routeName || '',
      startStop: route.startStop || '',
      endStop: route.endStop || '',
      stops: (route.stops || []).join(', '),
      fareAmount: route.fareAmount ?? '',
    });
    setModalError('');
    setShowModal(true);
  };

  const handleSubmit = async (event) => {
    event.preventDefault();
    setSaving(true);
    setModalError('');

    const stopsArray = formData.stops
      .split(',')
      .map((stop) => stop.trim())
      .filter(Boolean);

    const routeData = {
      ...formData,
      stops: stopsArray,
      fareAmount: parseFloat(formData.fareAmount),
    };

    try {
      const response = editingRoute
        ? await updateRoute(editingRoute._id, routeData)
        : await createRoute(routeData);

      if (response.success) {
        setShowModal(false);
        setStatus({
          tone: 'success',
          message: editingRoute ? 'Route updated successfully.' : 'Route created successfully.',
        });
        await fetchRoutes();
      }
    } catch (error) {
      console.error('Failed to save route:', error);
      setModalError(error.response?.data?.message || 'Failed to save route.');
    } finally {
      setSaving(false);
    }
  };

  const handleDelete = async (route) => {
    if (!window.confirm(`Delete ${route.routeName}? This cannot be undone.`)) return;

    try {
      const response = await deleteRoute(route._id);
      if (response.success) {
        setRoutes((current) => current.filter((item) => item._id !== route._id));
        setStatus({ tone: 'success', message: `${route.routeName} deleted.` });
      }
    } catch (error) {
      console.error('Failed to delete route:', error);
      setStatus({
        tone: 'error',
        message: error.response?.data?.message || 'Failed to delete route.',
      });
    }
  };

  const search = query.trim().toLowerCase();
  const filteredRoutes = routes.filter((route) => {
    const matchesSearch = [route.routeName, route.startStop, route.endStop].some((value) =>
      String(value || '').toLowerCase().includes(search)
    );
    const fare = Number(route.fareAmount || 0);
    const matchesFare =
      fareFilter === 'all' ||
      (fareFilter === 'low' && fare < 10) ||
      (fareFilter === 'medium' && fare >= 10 && fare <= 20) ||
      (fareFilter === 'high' && fare > 20);

    return matchesSearch && matchesFare;
  });

  const sortedRoutes = sortRows(filteredRoutes, sort, {
    routeName: (route) => route.routeName,
    path: (route) => `${route.startStop || ''} ${route.endStop || ''}`,
    stops: (route) => route.stops?.length || 0,
    fareAmount: (route) => Number(route.fareAmount || 0),
  });

  const handleSort = (key) => setSort((current) => toggleSort(current, key));

  const totalStops = routes.reduce((sum, route) => sum + (route.stops?.length || 0), 0);
  const averageFare = routes.length
    ? routes.reduce((sum, route) => sum + Number(route.fareAmount || 0), 0) / routes.length
    : 0;

  return (
    <DashboardLayout
      eyebrow="Network"
      title="Routes"
      description="The city's bus network, including stops, paths, and the fare charged on each route."
      actions={
        <Button onClick={openCreate}>
          <PlusIcon className="h-4 w-4" />
          Add route
        </Button>
      }
    >
      {loading ? (
        <LoadingState />
      ) : (
        <>
          <div className="grid grid-cols-1 gap-4 sm:grid-cols-3">
            <StatCard
              label="Total routes"
              value={routes.length}
              hint="Registered network"
              icon={<RouteIcon className="h-4 w-4" />}
            />
            <StatCard
              label="Average fare"
              value={money(averageFare)}
              hint="Across all routes"
              icon={<TicketIcon className="h-4 w-4" />}
            />
            <StatCard
              label="Total stops"
              value={totalStops}
              hint="Network coverage"
              icon={<MapPinIcon className="h-4 w-4" />}
            />
          </div>

          <div className="mt-6 space-y-3">
            {status && <Alert tone={status.tone}>{status.message}</Alert>}

            <Card>
              <CardHeader
                title="Route directory"
                description={`${filteredRoutes.length} of ${routes.length} routes`}
                actions={
                  <div className="flex flex-wrap items-center gap-2">
                    <SearchInput
                      value={query}
                      onChange={(event) => setQuery(event.target.value)}
                      placeholder="Search routes..."
                      className="w-full sm:w-56"
                    />
                    <TableFilter
                      label="Filter routes by fare"
                      value={fareFilter}
                      onChange={(event) => setFareFilter(event.target.value)}
                      options={[
                        { value: 'all', label: 'All fares' },
                        { value: 'low', label: 'Under ETB 10' },
                        { value: 'medium', label: 'ETB 10 – 20' },
                        { value: 'high', label: 'Above ETB 20' },
                      ]}
                    />
                  </div>
                }
              />

              {filteredRoutes.length === 0 ? (
                <EmptyState
                  icon={<RouteIcon className="h-4 w-4" />}
                  title={routes.length === 0 ? 'No routes yet' : 'No matching routes'}
                  description={
                    routes.length === 0
                      ? 'Create the first route to start building the network.'
                      : 'Try a different route name or stop.'
                  }
                  action={
                    routes.length === 0 ? (
                      <Button onClick={openCreate} size="sm">
                        <PlusIcon className="h-3.5 w-3.5" />
                        Add route
                      </Button>
                    ) : null
                  }
                />
              ) : (
                <TableWrap>
                  <Table>
                    <thead>
                      <tr>
                        <SortableTh sortKey="routeName" sort={sort} onSort={handleSort}>
                          Route
                        </SortableTh>
                        <SortableTh sortKey="path" sort={sort} onSort={handleSort}>
                          Path
                        </SortableTh>
                        <SortableTh sortKey="stops" sort={sort} onSort={handleSort}>
                          Stops
                        </SortableTh>
                        <SortableTh sortKey="fareAmount" sort={sort} onSort={handleSort}>
                          Fare
                        </SortableTh>
                        <Th className="text-right">Actions</Th>
                      </tr>
                    </thead>
                    <tbody>
                      {sortedRoutes.map((route) => (
                        <Tr key={route._id}>
                          <Td>
                            <div className="flex items-center gap-2.5">
                              <span className="flex h-7 w-7 shrink-0 items-center justify-center rounded-md border border-line bg-surface-2 text-muted">
                                <RouteIcon className="h-3.5 w-3.5" />
                              </span>
                              <span className="truncate font-medium text-ink">
                                {route.routeName}
                              </span>
                            </div>
                          </Td>
                          <Td className="whitespace-nowrap text-muted">
                            {route.startStop} → {route.endStop}
                          </Td>
                          <Td>
                            <Badge tone="neutral">{route.stops?.length || 0} stops</Badge>
                          </Td>
                          <Td className="whitespace-nowrap font-medium tabular-nums text-ink">
                            {money(route.fareAmount)}
                          </Td>
                          <Td>
                            <div className="flex items-center justify-end gap-1">
                              <Button
                                variant="ghost"
                                size="icon"
                                onClick={() => handleEdit(route)}
                                title={`Edit ${route.routeName}`}
                              >
                                <PencilIcon className="h-3.5 w-3.5" />
                              </Button>
                              <Button
                                variant="ghost"
                                size="icon"
                                onClick={() => handleDelete(route)}
                                title={`Delete ${route.routeName}`}
                                className="text-red-600 hover:bg-red-50 hover:text-red-700 dark:text-red-400 dark:hover:bg-red-950/40"
                              >
                                <TrashIcon className="h-3.5 w-3.5" />
                              </Button>
                            </div>
                          </Td>
                        </Tr>
                      ))}
                    </tbody>
                  </Table>
                </TableWrap>
              )}
            </Card>
          </div>

          <Modal
            open={showModal}
            onClose={() => setShowModal(false)}
            title={editingRoute ? 'Edit route' : 'Add route'}
            description={
              editingRoute
                ? 'Update the path, stops, or fare for this route.'
                : 'Create a new route for the city network.'
            }
            footer={
              <>
                <Button variant="secondary" onClick={() => setShowModal(false)}>
                  Cancel
                </Button>
                <Button type="submit" form="route-form" disabled={saving}>
                  {saving ? 'Saving...' : editingRoute ? 'Save changes' : 'Create route'}
                </Button>
              </>
            }
          >
            <form id="route-form" onSubmit={handleSubmit} className="space-y-4">
              {modalError && <Alert tone="error">{modalError}</Alert>}

              <Field label="Route name" htmlFor="routeName">
                <Input
                  id="routeName"
                  value={formData.routeName}
                  onChange={(event) =>
                    setFormData({ ...formData, routeName: event.target.value })
                  }
                  placeholder="e.g. Route 101"
                  required
                />
              </Field>

              <div className="grid grid-cols-1 gap-4 sm:grid-cols-2">
                <Field label="Start stop" htmlFor="startStop">
                  <Input
                    id="startStop"
                    value={formData.startStop}
                    onChange={(event) =>
                      setFormData({ ...formData, startStop: event.target.value })
                    }
                    placeholder="e.g. Megenagna"
                    required
                  />
                </Field>
                <Field label="End stop" htmlFor="endStop">
                  <Input
                    id="endStop"
                    value={formData.endStop}
                    onChange={(event) =>
                      setFormData({ ...formData, endStop: event.target.value })
                    }
                    placeholder="e.g. Bole"
                    required
                  />
                </Field>
              </div>

              <Field
                label="Stops"
                htmlFor="stops"
                hint="Separate each stop with a comma."
              >
                <Input
                  id="stops"
                  value={formData.stops}
                  onChange={(event) => setFormData({ ...formData, stops: event.target.value })}
                  placeholder="Megenagna, Kazanchis, Bole"
                  required
                />
              </Field>

              <Field label="Fare amount (ETB)" htmlFor="fareAmount">
                <Input
                  id="fareAmount"
                  type="number"
                  step="0.01"
                  min="0"
                  value={formData.fareAmount}
                  onChange={(event) =>
                    setFormData({ ...formData, fareAmount: event.target.value })
                  }
                  placeholder="15.00"
                  required
                />
              </Field>
            </form>
          </Modal>
        </>
      )}
    </DashboardLayout>
  );
};

export default Routes;
