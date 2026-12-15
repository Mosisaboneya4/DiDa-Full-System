import { useEffect, useState } from 'react';
import DashboardLayout from '../../components/DashboardLayout';
import {
  getAuthorityBuses,
  getRoutes,
  registerBus,
  updateBus,
} from '../../api/authority';
import {
  Alert,
  Avatar,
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
  Select,
  SortableTh,
  StatCard,
  Table,
  TableFilter,
  TableWrap,
  Td,
  Th,
  Tr,
} from '../../components/ui';
import { BusIcon, IdCardIcon, PencilIcon, PlusIcon, RouteIcon } from '../../components/icons';
import { sortRows, toggleSort } from '../../lib/table';

const emptyForm = {
  plateNumber: '',
  capacity: '',
  status: 'Active',
  assignedRouteId: '',
};

const Buses = () => {
  const [buses, setBuses] = useState([]);
  const [routes, setRoutes] = useState([]);
  const [loading, setLoading] = useState(true);
  const [query, setQuery] = useState('');
  const [statusFilter, setStatusFilter] = useState('all');
  const [routeFilter, setRouteFilter] = useState('all');
  const [sort, setSort] = useState({ key: 'plateNumber', direction: 'asc' });
  const [showModal, setShowModal] = useState(false);
  const [editingBus, setEditingBus] = useState(null);
  const [formData, setFormData] = useState(emptyForm);
  const [saving, setSaving] = useState(false);
  const [modalError, setModalError] = useState('');
  const [status, setStatus] = useState(null);

  const fetchBuses = async () => {
    try {
      const [busResponse, routeResponse] = await Promise.all([
        getAuthorityBuses(),
        getRoutes(),
      ]);
      if (busResponse.success) {
        setBuses(busResponse.data);
      }
      if (routeResponse.success) {
        setRoutes(routeResponse.data);
      }
    } catch (error) {
      console.error('Failed to fetch buses:', error);
      setStatus({ tone: 'error', message: 'Could not load buses.' });
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    fetchBuses();
  }, []);

  const openCreate = () => {
    setEditingBus(null);
    setFormData(emptyForm);
    setModalError('');
    setShowModal(true);
  };

  const openEdit = (bus) => {
    setEditingBus(bus);
    setFormData({
      plateNumber: bus.plateNumber || '',
      capacity: bus.capacity ?? '',
      status: bus.status || 'Active',
      assignedRouteId: bus.assignedRouteId?._id || bus.assignedRouteId || '',
    });
    setModalError('');
    setShowModal(true);
  };

  const handleSubmit = async (event) => {
    event.preventDefault();
    setSaving(true);
    setModalError('');

    const busData = {
      plateNumber: formData.plateNumber.trim(),
      capacity: parseInt(formData.capacity, 10),
      status: formData.status,
    };

    if (!busData.plateNumber || !Number.isInteger(busData.capacity) || busData.capacity < 1) {
      setModalError('Plate number and a capacity greater than zero are required.');
      setSaving(false);
      return;
    }

    if (editingBus) {
      busData.assignedRouteId = formData.assignedRouteId || null;
    }

    try {
      const response = editingBus
        ? await updateBus(editingBus._id, busData)
        : await registerBus(busData);

      if (response.success) {
        setShowModal(false);
        setStatus({
          tone: 'success',
          message: editingBus
            ? 'Bus updated successfully.'
            : 'Bus registered successfully.',
        });
        await fetchBuses();
      }
    } catch (error) {
      console.error('Failed to save bus:', error);
      setModalError(
        error.response?.data?.message ||
          (editingBus ? 'Failed to update bus.' : 'Failed to register bus.')
      );
    } finally {
      setSaving(false);
    }
  };

  const handleToggleStatus = async (bus) => {
    const nextStatus = bus.status === 'Active' ? 'Inactive' : 'Active';

    if (
      nextStatus === 'Inactive' &&
      !window.confirm(`Set ${bus.plateNumber} to Inactive?`)
    ) {
      return;
    }

    try {
      const response = await updateBus(bus._id, { status: nextStatus });
      if (!response.success) {
        throw new Error(response.message || 'Failed to update bus status.');
      }
      setStatus({
        tone: 'success',
        message: `${bus.plateNumber} is now ${nextStatus.toLowerCase()}.`,
      });
      await fetchBuses();
    } catch (error) {
      console.error('Failed to update bus status:', error);
      setStatus({
        tone: 'error',
        message:
          error.response?.data?.message ||
          error.message ||
          'Failed to update bus status.',
      });
    }
  };

  const search = query.trim().toLowerCase();
  const filteredBuses = buses.filter((bus) => {
    const matchesSearch = [
      bus.plateNumber,
      bus.status,
      bus.assignedDriverId?.fullName,
      bus.assignedRouteId?.routeName,
    ].some((value) => String(value || '').toLowerCase().includes(search));
    const matchesStatus = statusFilter === 'all' || bus.status === statusFilter;
    const routeState = bus.assignedRouteId ? 'assigned' : 'unassigned';
    const matchesRoute = routeFilter === 'all' || routeState === routeFilter;

    return matchesSearch && matchesStatus && matchesRoute;
  });

  const sortedBuses = sortRows(filteredBuses, sort, {
    plateNumber: (bus) => bus.plateNumber,
    capacity: (bus) => Number(bus.capacity || 0),
    status: (bus) => bus.status,
    driver: (bus) => bus.assignedDriverId?.fullName || '',
    route: (bus) => bus.assignedRouteId?.routeName || '',
  });

  const handleSort = (key) => setSort((current) => toggleSort(current, key));

  const activeCount = buses.filter((bus) => bus.status === 'Active').length;
  const assignedCount = buses.filter((bus) => bus.assignedDriverId).length;

  return (
    <DashboardLayout
      eyebrow="Network"
      title="Buses"
      description="Register vehicles, assign routes, and monitor how the fleet is assigned across routes and drivers."
      actions={
        <Button onClick={openCreate}>
          <PlusIcon className="h-4 w-4" />
          Register bus
        </Button>
      }
    >
      {loading ? (
        <LoadingState />
      ) : (
        <>
          <div className="grid grid-cols-1 gap-4 sm:grid-cols-3">
            <StatCard
              label="Total buses"
              value={buses.length}
              hint="Registered fleet"
              icon={<BusIcon className="h-4 w-4" />}
            />
            <StatCard
              label="Active"
              value={activeCount}
              hint="Available for service"
              icon={<BusIcon className="h-4 w-4" />}
            />
            <StatCard
              label="Assigned drivers"
              value={assignedCount}
              hint="Vehicles with a driver"
              icon={<IdCardIcon className="h-4 w-4" />}
            />
          </div>

          <div className="mt-6 space-y-3">
            {status && <Alert tone={status.tone}>{status.message}</Alert>}

            <Card>
              <CardHeader
                title="Registered buses"
                description={`${filteredBuses.length} of ${buses.length} vehicles`}
                actions={
                  <div className="flex flex-wrap items-center gap-2">
                    <SearchInput
                      value={query}
                      onChange={(event) => setQuery(event.target.value)}
                      placeholder="Search buses..."
                      className="w-full sm:w-56"
                    />
                    <TableFilter
                      label="Filter buses by status"
                      value={statusFilter}
                      onChange={(event) => setStatusFilter(event.target.value)}
                      options={[
                        { value: 'all', label: 'All statuses' },
                        { value: 'Active', label: 'Active' },
                        { value: 'Inactive', label: 'Inactive' },
                      ]}
                    />
                    <TableFilter
                      label="Filter buses by route assignment"
                      value={routeFilter}
                      onChange={(event) => setRouteFilter(event.target.value)}
                      options={[
                        { value: 'all', label: 'All routes' },
                        { value: 'assigned', label: 'Route assigned' },
                        { value: 'unassigned', label: 'No route' },
                      ]}
                    />
                  </div>
                }
              />

              {filteredBuses.length === 0 ? (
                <EmptyState
                  icon={<BusIcon className="h-4 w-4" />}
                  title={buses.length === 0 ? 'No buses registered' : 'No matching buses'}
                  description={
                    buses.length === 0
                      ? 'Register the first bus to add it to the fleet.'
                      : 'Try a different plate number, driver, or route.'
                  }
                  action={
                    buses.length === 0 ? (
                      <Button onClick={openCreate} size="sm">
                        <PlusIcon className="h-3.5 w-3.5" />
                        Register bus
                      </Button>
                    ) : null
                  }
                />
              ) : (
                <TableWrap>
                  <Table>
                    <thead>
                      <tr>
                        <SortableTh sortKey="plateNumber" sort={sort} onSort={handleSort}>
                          Bus
                        </SortableTh>
                        <SortableTh sortKey="capacity" sort={sort} onSort={handleSort}>
                          Capacity
                        </SortableTh>
                        <SortableTh sortKey="status" sort={sort} onSort={handleSort}>
                          Status
                        </SortableTh>
                        <SortableTh sortKey="driver" sort={sort} onSort={handleSort}>
                          Driver
                        </SortableTh>
                        <SortableTh sortKey="route" sort={sort} onSort={handleSort}>
                          Route
                        </SortableTh>
                        <Th className="text-right">Actions</Th>
                      </tr>
                    </thead>
                    <tbody>
                      {sortedBuses.map((bus) => (
                        <Tr key={bus._id}>
                          <Td>
                            <div className="flex items-center gap-2.5">
                              <span className="flex h-7 w-7 shrink-0 items-center justify-center rounded-md border border-line bg-surface-2 text-muted">
                                <BusIcon className="h-3.5 w-3.5" />
                              </span>
                              <span className="font-mono text-[13px] font-medium text-ink">
                                {bus.plateNumber}
                              </span>
                            </div>
                          </Td>
                          <Td className="whitespace-nowrap text-muted">{bus.capacity} seats</Td>
                          <Td>
                            <Badge tone={bus.status === 'Active' ? 'green' : 'red'} dot>
                              {bus.status}
                            </Badge>
                          </Td>
                          <Td>
                            {bus.assignedDriverId ? (
                              <div className="flex items-center gap-2.5">
                                <Avatar
                                  name={bus.assignedDriverId.fullName}
                                  className="h-7 w-7 text-[10px]"
                                />
                                <span className="truncate text-[13px] text-ink">
                                  {bus.assignedDriverId.fullName}
                                </span>
                              </div>
                            ) : (
                              <span className="text-xs text-muted">Unassigned</span>
                            )}
                          </Td>
                          <Td>
                            {bus.assignedRouteId ? (
                              <div className="flex items-start gap-2">
                                <RouteIcon className="mt-0.5 h-3.5 w-3.5 shrink-0 text-faint" />
                                <div className="min-w-0">
                                  <p className="truncate text-[13px] text-ink">
                                    {bus.assignedRouteId.routeName}
                                  </p>
                                  <p className="truncate text-xs text-muted">
                                    {bus.assignedRouteId.startStop} →{' '}
                                    {bus.assignedRouteId.endStop}
                                  </p>
                                </div>
                              </div>
                            ) : (
                              <span className="text-xs text-muted">No route</span>
                            )}
                          </Td>
                          <Td>
                            <div className="flex items-center justify-end gap-1">
                              <Button
                                variant="ghost"
                                size="icon"
                                onClick={() => openEdit(bus)}
                                title={`Edit ${bus.plateNumber}`}
                              >
                                <PencilIcon className="h-3.5 w-3.5" />
                              </Button>
                              <Button
                                variant="secondary"
                                size="sm"
                                onClick={() => handleToggleStatus(bus)}
                              >
                                {bus.status === 'Active' ? 'Deactivate' : 'Activate'}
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
            title={editingBus ? 'Edit bus' : 'Register bus'}
            description={
              editingBus
                ? 'Update the vehicle details, status, or route assignment.'
                : 'Add a new vehicle to the city fleet.'
            }
            footer={
              <>
                <Button variant="secondary" onClick={() => setShowModal(false)}>
                  Cancel
                </Button>
                <Button type="submit" form="bus-form" disabled={saving}>
                  {saving
                    ? 'Saving...'
                    : editingBus
                      ? 'Save changes'
                      : 'Register bus'}
                </Button>
              </>
            }
          >
            <form id="bus-form" onSubmit={handleSubmit} className="space-y-4">
              {modalError && <Alert tone="error">{modalError}</Alert>}

              <Field label="Plate number" htmlFor="plateNumber">
                <Input
                  id="plateNumber"
                  value={formData.plateNumber}
                  onChange={(event) =>
                    setFormData({ ...formData, plateNumber: event.target.value })
                  }
                  placeholder="e.g. BUS-004"
                  required
                />
              </Field>

              <div className="grid grid-cols-1 gap-4 sm:grid-cols-2">
                <Field label="Capacity" htmlFor="capacity">
                  <Input
                    id="capacity"
                    type="number"
                    min="1"
                    value={formData.capacity}
                    onChange={(event) =>
                      setFormData({ ...formData, capacity: event.target.value })
                    }
                    placeholder="45"
                    required
                  />
                </Field>
                <Field label="Status" htmlFor="status">
                  <Select
                    id="status"
                    value={formData.status}
                    onChange={(event) =>
                      setFormData({ ...formData, status: event.target.value })
                    }
                  >
                    <option value="Active">Active</option>
                    <option value="Inactive">Inactive</option>
                  </Select>
                </Field>
              </div>

              {editingBus ? (
                <Field
                  label="Assigned route"
                  htmlFor="assignedRouteId"
                  hint="The driver of this bus will see this route."
                >
                  <Select
                    id="assignedRouteId"
                    value={formData.assignedRouteId}
                    onChange={(event) =>
                      setFormData({ ...formData, assignedRouteId: event.target.value })
                    }
                  >
                    <option value="">No route</option>
                    {routes.map((route) => (
                      <option key={route._id} value={route._id}>
                        {route.routeName} ({route.startStop} → {route.endStop})
                      </option>
                    ))}
                  </Select>
                </Field>
              ) : null}
            </form>
          </Modal>
        </>
      )}
    </DashboardLayout>
  );
};

export default Buses;
