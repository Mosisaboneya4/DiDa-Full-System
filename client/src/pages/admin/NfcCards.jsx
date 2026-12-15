import { useCallback, useEffect, useState } from 'react';
import DashboardLayout from '../../components/DashboardLayout';
import { createNfcCard, getNfcCards } from '../../api/admin';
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
  Table,
  TableFilter,
  TableWrap,
  Td,
  Tr,
} from '../../components/ui';
import { NfcIcon, PlusIcon } from '../../components/icons';
import { sortRows, toggleSort } from '../../lib/table';

const NfcCards = () => {
  const [cards, setCards] = useState([]);
  const [loading, setLoading] = useState(true);
  const [query, setQuery] = useState('');
  const [statusFilter, setStatusFilter] = useState('all');
  const [sort, setSort] = useState({ key: 'cardUID', direction: 'asc' });
  const [showModal, setShowModal] = useState(false);
  const [form, setForm] = useState({ cardUID: '', printNumber: '', nickname: '' });
  const [formError, setFormError] = useState('');
  const [saving, setSaving] = useState(false);
  const [notice, setNotice] = useState(null);

  const fetchCards = useCallback(async () => {
    try {
      const response = await getNfcCards();
      if (response.success) {
        setCards(response.data);
      }
    } catch (error) {
      console.error('Failed to fetch NFC cards:', error);
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    fetchCards();
  }, [fetchCards]);

  const search = query.trim().toLowerCase();
  const filteredCards = cards.filter((card) => {
    const matchesSearch = [card.cardUID, card.printNumber, card.nickname, card.passengerId?.fullName]
      .some((value) => String(value || '').toLowerCase().includes(search));
    const cardStatus = card.passengerId ? 'Claimed' : 'Unassigned';
    const matchesStatus = statusFilter === 'all' || cardStatus === statusFilter;

    return matchesSearch && matchesStatus;
  });

  const sortedCards = sortRows(filteredCards, sort, {
    cardUID: (card) => card.cardUID,
    printNumber: (card) => card.printNumber,
    nickname: (card) => card.nickname,
    status: (card) => (card.passengerId ? 'Claimed' : 'Unassigned'),
  });

  const handleSort = (key) => setSort((current) => toggleSort(current, key));

  const openCreate = () => {
    setForm({ cardUID: '', printNumber: '', nickname: '' });
    setFormError('');
    setShowModal(true);
  };

  const handleSubmit = async (event) => {
    event.preventDefault();
    setSaving(true);
    setFormError('');

    try {
      const payload = {
        cardUID: form.cardUID.trim(),
        printNumber: form.printNumber.trim(),
        nickname: form.nickname.trim(),
      };

      if (!payload.cardUID) {
        throw new Error('Card UID is required.');
      }
      if (payload.printNumber) {
        payload.printNumber = payload.printNumber.trim();
      }

      const response = await createNfcCard(payload);
      if (!response.success) {
        throw new Error(response.message || 'Failed to create the card.');
      }

      setShowModal(false);
      setNotice({
        tone: 'success',
        message: `Card ${payload.cardUID} created. Passengers can claim it by scanning or by entering the print number.`,
      });
      await fetchCards();
    } catch (error) {
      setFormError(error.message || 'Failed to create the card.');
    } finally {
      setSaving(false);
    }
  };

  return (
    <DashboardLayout
      eyebrow="Administration"
      title="NFC cards"
      description="Cards pre-registered by an administrator. Passengers claim them by scanning the card or by entering the printed number."
      actions={
        <Button onClick={openCreate}>
          <PlusIcon className="h-4 w-4" />
          Add card
        </Button>
      }
    >
      {notice ? <Alert tone={notice.tone}>{notice.message}</Alert> : null}

      {loading ? (
        <LoadingState />
      ) : (
        <Card>
          <CardHeader
            title="All NFC cards"
            description={`${filteredCards.length} of ${cards.length} cards`}
            actions={
              <div className="flex flex-wrap items-center gap-2">
                <SearchInput
                  value={query}
                  onChange={(event) => setQuery(event.target.value)}
                  placeholder="Search cards..."
                  className="w-full sm:w-56"
                />
                <TableFilter
                  label="Filter by status"
                  value={statusFilter}
                  onChange={(event) => setStatusFilter(event.target.value)}
                  options={[
                    { value: 'all', label: 'All statuses' },
                    { value: 'Claimed', label: 'Claimed' },
                    { value: 'Unassigned', label: 'Unassigned' },
                  ]}
                />
              </div>
            }
          />

          {filteredCards.length === 0 ? (
            <EmptyState
              icon={<NfcIcon className="h-4 w-4" />}
              title={cards.length === 0 ? 'No NFC cards yet' : 'No matching cards'}
              description={
                cards.length === 0
                  ? 'Admin-created cards will appear here. Each card needs a card UID; a print number is generated if you leave it blank.'
                  : 'Try a different card UID, print number, or passenger.'
              }
            />
          ) : (
            <TableWrap>
              <Table>
                <thead>
                  <tr>
                    <SortableTh sortKey="cardUID" sort={sort} onSort={handleSort}>
                      Card UID
                    </SortableTh>
                    <SortableTh sortKey="printNumber" sort={sort} onSort={handleSort}>
                      Print number
                    </SortableTh>
                    <SortableTh sortKey="nickname" sort={sort} onSort={handleSort}>
                      Nickname
                    </SortableTh>
                    <SortableTh sortKey="status" sort={sort} onSort={handleSort}>
                      Status
                    </SortableTh>
                  </tr>
                </thead>
                <tbody>
                  {sortedCards.map((card) => (
                    <Tr key={card._id}>
                      <Td className="font-mono text-[13px] text-ink">
                        {card.cardUID}
                      </Td>
                      <Td className="whitespace-nowrap font-mono text-[13px] text-muted">
                        {card.printNumber || '—'}
                      </Td>
                      <Td className="text-[13px] text-muted">{card.nickname || '—'}</Td>
                      <Td>
                        {card.passengerId ? (
                          <Badge tone="green">Claimed</Badge>
                        ) : (
                          <Badge tone="neutral">Unassigned</Badge>
                        )}
                      </Td>
                    </Tr>
                  ))}
                </tbody>
              </Table>
            </TableWrap>
          )}
        </Card>
      )}

      <Modal
        open={showModal}
        onClose={() => setShowModal(false)}
        title="Add NFC card"
        description="Register a physical NFC card. Admin-generated print numbers can be used by passengers without NFC support."
        footer={
          <>
            <Button variant="secondary" onClick={() => setShowModal(false)}>
              Cancel
            </Button>
            <Button type="submit" form="nfc-form" disabled={saving}>
              {saving ? 'Saving...' : 'Create card'}
            </Button>
          </>
        }
      >
        <form id="nfc-form" onSubmit={handleSubmit} className="space-y-4">
          {formError ? <Alert tone="error">{formError}</Alert> : null}

          <Field label="Card UID" htmlFor="nfc-cardUID">
            <Input
              id="nfc-cardUID"
              value={form.cardUID}
              onChange={(event) => setForm({ ...form, cardUID: event.target.value })}
              required
            />
          </Field>

          <Field
            label="Print number"
            htmlFor="nfc-printNumber"
            hint="Leave empty to generate a random print number."
          >
            <Input
              id="nfc-printNumber"
              value={form.printNumber}
              onChange={(event) => setForm({ ...form, printNumber: event.target.value })}
            />
          </Field>

          <Field label="Nickname (optional)" htmlFor="nfc-nickname">
            <Input
              id="nfc-nickname"
              value={form.nickname}
              onChange={(event) => setForm({ ...form, nickname: event.target.value })}
            />
          </Field>
        </form>
      </Modal>
    </DashboardLayout>
  );
};

export default NfcCards;
